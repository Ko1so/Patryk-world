# Roblox platform facts for the egg / pet / hatch rebuild

Research date: 2026-12-30. The Roblox docs pages used carry `last_updated` 2026-12-18; the Studio best-practices list was updated 2026-12-15.
Method: official docs, DevForum, Studio MCP *documentation* tools, a script that parsed the local GLBs, a listing of the sound files in the installed Roblox versions, read-only grep of `src/`.
Not done: no Studio run, no playtest, no upload, no device measurement. Code samples below are **untested patterns**.

Labels: **[DOC]** official docs/skill, **[STAFF]** Roblox staff post, **[COMM]** community evidence only, **[LOCAL]** checked in this repo or on this PC, **[REC]** my own recommendation, **UNVERIFIED** not confirmed.

## 0. Decisions in short

| Question | Answer |
|---|---|
| Where should the hatch cinematic render? | A real client-built 3D stage in Workspace. ViewportFrame only for icons and cards. |
| How do meshes get in? | Upload the **10 pack GLBs** (not 50 files) as Open Cloud `Model`, straighten scale/yaw/position, export one `.rbxm` per pack to `src/shared/Assets/SpacePacks`. `SpaceModels.luau` then uses them with no code change (task M16-02). |
| What will break on import? | Scale (3.57x), yaw and position. Lost flat colours do not matter for the space packs, because `SpaceModels.Copy` sets colour and material itself. |
| Camera | `Scriptable`, one `BindToRenderStep`, set `Camera.Focus` every frame, one idempotent `restore()`. |
| Audio | New hatch audio on the Audio API; leave working `Sound` code alone. |
| EditableMesh fallback | Technically possible, not worth building on. |
| Odds on the reveal card | Not required. Odds *before* a Robux-linked roll are. |

---

## 1. Mesh import

### Limits
- **20,000 triangles per mesh** in the official specification. Meshes must be watertight with no zero-thickness faces. [DOC] https://create.roblox.com/docs/art/modeling/specifications . Staff call it a hard rendering limitation; the importer tries to simplify anything above it. [STAFF] https://devforum.roblox.com/t/3d-importer-support-for-gltf-files-beta/2320761
- `AGENTS.md` and `.agents/rules/3d-asset-roblox.md` say 10,000. That is stricter than the platform. [REC] Keep it as a house rule, but do not describe it as the Roblox limit.
- Open Cloud: `POST https://apis.roblox.com/assets/v1/assets`, `assetType: Model`, formats `.fbx .gltf .glb .rbxm .rbxmx`, **20 MB per file**, one asset per call. The result is a package: a Model holding one or more MeshParts. `Mesh` is not usable as the type for raw files. Poll `/assets/v1/operations/{id}` and check `moderationResult.moderationState`. [DOC] https://create.roblox.com/docs/cloud/guides/usage-assets
- Updating content: the guide says only `.fbx` can be updated by PATCH. A changed GLB should be planned as a **new asset id**. [DOC] same page
- Images: under 8000x8000 px. Audio: 20 MB, up to 7 minutes. [DOC] same page
- Studio MCP `open_cloud_invoke` needs scopes `asset:read` and `asset:write`, an approved upload folder, max 5 files of 20 MB per call. **Uploads are permanent**: Open Cloud cannot delete Models or Images. [DOC] Studio skill `rbx-import-asset`

### Several materials in one GLB
- Hierarchy: top Model, then a Model per mesh node, then **one MeshPart per glTF primitive**. One primitive per material, so **N materials = N MeshParts**. If a node and its mesh share a name the node gets a `_Node` suffix. [DOC] https://create.roblox.com/docs/studio/importer
- [LOCAL] The space models, measured by parsing every GLB:

| Set | Files | Primitives per file | Triangles | Vertex colours |
|---|---|---|---|---|
| Source eggs `egg_*.glb` | 10 | 4-6 | 2,164-9,852 | none |
| Source pets `pet_*.glb` | 30 | 3-7 | 2,240-13,610 | none |
| Source landmarks `area_*.glb` | 10 | 3-5 | 2,676-8,138 | none |
| **Upload packs `packs/space_pack_*.glb`** | 10 | 21-29 | 15,168-20,984 per pack, **max 3,000 per mesh** | all 245 meshes |

- Each pack holds 5 models (1 egg, 3 pets, 1 landmark), one mesh per material slot, named `<model>__<slot>`. Inside the packs an egg is 2,164-5,268 triangles in 4-6 MeshParts, a pet 2,240-3,730 in 3-7. **That already fits a phone budget; no further merging is needed.** Files are 0.36-0.53 MB, far under 20 MB.
- The pack route already exists: `src/shared/Utils/SpaceModels.luau` clones the slots, sets colour, material (`glow` Neon, `glass` Glass, `metal` Metal), anchoring and collision, and returns nil when a pack is missing so callers build a part-based look. `src/shared/Assets` does not exist in the repo, so **space eggs and pets show the part-built fallback** (unless the packs were placed only in the live Studio place, which I did not check). Open task: `M16-02` in `docs/tasks.json`.

### Vertex colours
- The importer supports them for `.fbx` and `.gltf` ("Ignore Vertex Colors" is off by default). [DOC] importer page. They are **multiplied by `MeshPart.Color`**, and the default colour is Medium Stone Grey, so set `Color` to white or the result is dark. [COMM] https://devforum.roblox.com/t/vertex-colored-meshes-using-blender-and-studio/3050119
- The docs recommend vertex painting to save texture memory and draw calls. [DOC] https://create.roblox.com/docs/art/blender
- [LOCAL] In the packs `COLOR_0` is pure grey shading (baked ambient occlusion, values 0.53-1.0, no hue; `scripts/space_pack/finish_packs.py:5`). Multiplied by the slot colour that `SpaceModels` sets, it gives soft shadows in the creases. **If it is lost, only that shading is lost, not the colours.**
- UNVERIFIED: whether `COLOR_0` survives the Open Cloud GLB route (the statement above is about the Studio importer) and whether it is read as linear or sRGB.

### How an uploaded GLB arrives
From the official `rbx-import-asset` skill, which says the importer regularly changes scale, rotation and colours. [DOC]

| Property | What to expect | Repair |
|---|---|---|
| Scale | Metres are read as studs: **3.57x too small** | `model:ScaleTo(model:GetScale() * expectedHeight / actualHeight)` |
| Rotation | Arbitrary yaw | Compare against an asymmetric feature (face, beak), then fix the pivot |
| Pivot / position | Not reliable | Recompute from the bounding box, bottom centre |
| Anchoring | Parts arrive **unanchored** | Anchor all, `CanCollide/CanTouch/CanQuery = false`, `Massless` |
| Flat colour | Plain `baseColorFactor` often **dropped to grey** (about 0.64, 0.64, 0.65) | Set `MeshPart.Color` from the source file, converted linear to sRGB |
| Emissive | Not in the documented import | `Material = Neon`, or `SurfaceAppearance` emissive properties |

Linear to sRGB per channel: `c <= 0.0031308 and 12.92 * c or 1.055 * c ^ (1/2.4) - 0.055`.

[LOCAL] All 92 GLBs under `assets/models` have **zero textures**, so any model placed without `SpaceModels` (the older lobby props, new core eggs) can turn grey and needs a name-to-colour table like the generated `SpaceModelLooks.luau`.

[LOCAL] **The trap in our case:** `SpaceModels.Copy` uses `template.Mesh.CFrame` directly as the offset from the model's origin (bottom centre, y = 0), and `part.Size` as the size at scale 1. An imported pack that is 3.57x too small, turned, or shifted would load without any error and look wrong. Before exporting the `.rbxm`: scale the pack, turn it to face -Z, and move it so the shared origin is at (0, 0, 0). Check each model's bounding box against `SpaceModels.GetSize(name)`. Worked example: `egg_stellar` is 1.086 m high in the pack and `SpaceModelLooks` expects 3.88 studs, so the factor is exactly 3.5714 if metres arrive as studs.

Repairs exist only on the local copy; the uploaded package stays unrepaired. Save the repaired models in the place or as `.rbxm`, and do not re-insert by asset id at runtime expecting them to look right. [DOC]

### Runtime notes
- The importer does not de-duplicate. Upload each mesh once and clone. [DOC]
- `MeshPart.MeshId` is read-only at runtime. Use `AssetService:CreateMeshPartAsync()` or `MeshPart:ApplyMesh()`. [DOC]
- `RenderFidelity.Automatic`: highest detail under 250 studs, medium 250-500, lowest from 500. The camera is close in a hatch, so Automatic is fine. [DOC]

---

## 2. ViewportFrame or a real 3D scene

### What a ViewportFrame can do
Source unless marked: [DOC] https://create.roblox.com/docs/reference/engine/classes/ViewportFrame

| Feature | In ViewportFrame |
|---|---|
| Shadows | No |
| Post-processing (bloom, DoF, colour correction) | No |
| Neon, Glass | Render at the lowest quality, so no neon glow |
| Metal / reflections | Environment light counts as 0 unless a `Sky` is a child |
| Lights | One directional light plus `Ambient` |
| SurfaceAppearance | Works |
| Animation | Works with a `WorldModel`. No physics. |
| ParticleEmitter, Beam, Trail, PointLight, BillboardGui | Do not render. **[COMM] only**, no staff statement found |
| Highlight | UNVERIFIED |

Community threads: [lights](https://devforum.roblox.com/t/viewportframes-not-showing-light-objects-in-parts/2686601), [trails](https://devforum.roblox.com/t/trail-in-a-viewport/2133446), [particles](https://devforum.roblox.com/t/particleemitters-in-viewportframes/252266), [beams](https://devforum.roblox.com/t/beams-not-appearing-in-viewports/2168115).

`ParticleEmitter2D` (particles in UI) is still a **Studio beta**. [DOC] https://create.roblox.com/docs/ui/2D-particle-emitters . A Nov 2026 wrapper built on it says it does not work in live games yet. [COMM] https://devforum.roblox.com/t/richviewport-particles-in-viewportframe/5000986

### Recommendation: real scene in Workspace
Everything that makes a hatch exciting (light through cracks, sparks, beams, bloom, neon) is missing from ViewportFrame. The current incubator overlay is a ViewportFrame scene ([LOCAL] `src/client/UI/EggHatchOverlayController.luau:937-960`), so it can never have them. The space reveal already runs in the world and is the better base.

### Budget
Published reference points:
- Example baseline for a whole scene: under 1,000 draw calls and 1,000,000 triangles. [DOC] https://create.roblox.com/docs/performance-optimization/design
- For 60 FPS on most phones: **500 draw calls and 500,000 triangles**, UI draw calls a concern above about 150, memory under 1.3 GB on 2 GB phones, **one draw call per particle emitter**. [COMM, guest article] https://devforum.roblox.com/t/real-world-building-and-scripting-optimization-for-roblox/3127146
- Same mesh + same material/texture = one instanced draw call. Shadows switch off below quality level 4. Layered transparency (overdraw) is expensive. [DOC] https://create.roblox.com/docs/performance-optimization/improve
- ParticleEmitter rate cap: **400/s, 100/s on mobile**. Flipbooks max 30 fps and are dropped on low memory. [DOC] https://create.roblox.com/docs/effects/particle-emitters

**Hatch stage budget [REC], derived from the above and not measured on a device.** The map still renders behind the stage unless the camera looks away from it, so the stage gets roughly 10-15 % of the phone budget.

| Item | Cap |
|---|---|
| Draw calls for the stage | 60 |
| Triangles, stage total | 40,000 |
| Egg / pet | 6,000 / 4,000 triangles (the packs already comply) |
| BaseParts | 40, from at most 15 unique meshes |
| Particle emitters | 6 |
| One burst / alive at once | 80 / 150 particles, small sizes |
| Lights | 1 key + 1 accent `PointLight`, `Shadows = false`, `Range` up to 30 |
| Beams / trails | 4 / 2 |
| Highlight | 1, reused |
| Post effects | ColorCorrection + Bloom only |
| UI draw calls | 100 |

---

## 3. Camera takeover

Sources: [DOC] https://create.roblox.com/docs/reference/engine/classes/Camera , https://create.roblox.com/docs/reference/engine/classes/RunService , https://create.roblox.com/docs/workspace/streaming

- `CameraType = Scriptable` stops the default scripts from writing `CFrame`.
- `CameraSubject` cannot be nil. Restore it to the **current** character's Humanoid, not a saved one.
- `FieldOfView`: default 70, range 1-120, vertical.
- **`Camera.Focus` is not updated for you in Scriptable mode**, and dynamic lights may not render far from Focus. Set it every frame. [LOCAL] No code in `src/` sets `Camera.Focus` or `CameraType.Scriptable` today, so this is new ground here.
- `RenderPriority`: First 0, Input 100, **Camera 200**, Character 300, Last 2000. Equal priority runs in random order. `BindToRenderStep` needs the number, so pass `.Value`.
- Respawn: several players report `CameraType` going back to `Custom` on spawn, in one case 30-50 frames late; others report a camera stuck after death. [COMM] https://devforum.roblox.com/t/cameracameratype-gets-reset-to-enumcameratypecustom-on-game-starting/3032466 , https://devforum.roblox.com/t/how-to-change-the-cameratype-safely/837089 . Handle both.

[LOCAL] The current space reveal keeps `CameraType` on Custom and lerps `camera.CFrame` at priority Camera + 3 (`EggGambleController.luau:864-866`, `:1227`). That cannot leave the camera stuck and keeps Focus on the player. It suits a stage **near the player**. A stage far away needs Scriptable + Focus.

### Untested pattern

```lua
local STEP = "HatchCinematic"
local active = false

local function restore()
	if not active then return end
	active = false
	RunService:UnbindFromRenderStep(STEP)
	local camera = Workspace.CurrentCamera
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if camera then
		camera.FieldOfView = savedFov
		if humanoid then camera.CameraSubject = humanoid end
		camera.CameraType = Enum.CameraType.Custom
	end
	janitor:Cleanup() -- stage, sounds, input context, UI
end

local function step(dt: number)
	local ok, err = xpcall(evaluate, debug.traceback, dt)
	local camera = Workspace.CurrentCamera
	if not ok or not camera then warn(err) restore() return end
	camera.CameraType = Enum.CameraType.Scriptable -- survives a late reset
	camera.CFrame = pose
	camera.Focus = CFrame.new(stageCentre)
end
RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 1, step)
```

Call `restore()` from: finish, skip, error, `Humanoid.Died`, `CharacterRemoving`, `CharacterAdded`, and a watchdog (timeline length + 2 s). Set `ScreenGui.ResetOnSpawn = false`.

### StreamingEnabled and a distant stage
- Instances created or cloned by client scripts are **exempt from streaming out**, unless parented under a server-created instance. [DOC] So clone into a Folder the client made. Clone; do not reparent the original out of ReplicatedStorage, because that makes it eligible to stream out. [DOC] https://create.roblox.com/docs/workspace/streaming/techniques
- `Player.ReplicationFocus` and `RequestStreamAroundAsync` are therefore **not needed** for a local stage. They are server-side tools and cost bandwidth.
- Client physics only runs in streamed-in areas, even for local parts. **Anchor everything and move it by CFrame.** [DOC]
- [LOCAL] `default.project.json` does not set `StreamingEnabled`. The live place's value is UNVERIFIED.

### Distance and float precision
- Positions are 32-bit floats. Step size (my calculation): 8,000 studs 0.0005; 30,000 studs 0.002; 60,000 studs 0.004; 500,000 studs 0.03. Players report visible trouble from about 8,000 studs. [COMM] https://devforum.roblox.com/t/loss-of-precision-causes-game-breaking-issues-at-distances-far-from-origin/202782
- The Workspace reference says parts do not simulate or render properly at great distance, and clamps `FallenPartsDestroyHeight` to +/-50,000 for that reason. [DOC]
- [REC] Put the stage **high in the sky, |x|, |y|, |z| under 10,000 studs**, at least 1,000 studs from the map. Do not put it below the map: `FallenPartsDestroyHeight` removes falling parts there.
- [LOCAL] `EggGambleStage.luau:78` parks hidden parts at (60000, 9000, 60000). Fine for hiding, not for showing.

---

## 4. Audio

- The Audio API (`AudioPlayer`, `Wire`, `AudioFader`, `AudioDeviceOutput`) is the recommended route for new work. `Sound` is "discouraged" but **not deprecated**; working code can stay. [DOC] best practices list, https://create.roblox.com/docs/audio/objects
- [LOCAL] The repo uses `Sound` everywhere and has no `AudioPlayer`.

| Need | API |
|---|---|
| Asset | `AudioPlayer.Asset` (`AssetId` is deprecated) |
| Pitch by speed | `PlaybackSpeed` 0-20 |
| Pitch without speed | `AudioPitchShifter.Pitch` 0.5-2, adds latency |
| Volume | `AudioPlayer.Volume` 0-10, `AudioFader.Volume` 0-10 for the bus |
| Sync to the crack frame | `Play(atTime)` / `Stop(atTime)` with `SoundService:GetMixerTime()` |
| Ready check | `AutoLoad` (default true) and `IsReady` |
| 2D output | Players, wires and `AudioDeviceOutput` in SoundService, no listener needed |

Chain: `AudioPlayer -> Wire -> AudioFader (hatch bus) -> Wire -> AudioDeviceOutput`. Fade the bus on skip rather than each sound.

Preloading: `ContentProvider:PreloadAsync(instances, callback)`. The docs do not say whether it covers `AudioPlayer` (UNVERIFIED), so create the players ahead of time and check `IsReady`. PreloadAsync does not support SurfaceAppearance. [DOC]

### Built-in sounds that exist now
[LOCAL] 11 files, identical in 10 installed Player/Studio versions, usable as `rbxasset://sounds/<file>`:
`action_falling.ogg`, `action_footsteps_plastic.mp3`, `action_get_up.mp3`, `action_jump.mp3`, `action_jump_land.mp3`, `action_swim.mp3`, `impact_explosion_03.mp3`, `impact_water.mp3`, `oof.ogg`, `ouch.ogg`, `volume_slider.ogg`.
Old names such as `electronicpingshort.wav`, `bass.wav` and `uuhhh.mp3` are **not on disk**. Whether the engine maps them is UNVERIFIED; do not use them. The three the repo uses (`impact_explosion_03`, `volume_slider`, `action_jump`) all exist.

### Licensed sounds and permissions
- Audio from Roblox and its partners (APM, Monstercat, Pro Sound Effects and others) stays public and can be used in any experience. Private audio plays only if the uploader owns the experience or has granted access. [STAFF, Mar 2022] https://devforum.roblox.com/t/action-needed-upcoming-changes-to-asset-privacy-for-audio/1701697
- Community-uploaded public SFX (under 10 s) must be added to the inventory first. [STAFF, May 2024] https://devforum.roblox.com/t/public-sound-effects-upload-are-now-available-for-creators/2980704
- The Creator Store holds 100,000+ professional tracks and SFX. [DOC] https://create.roblox.com/docs/audio/assets
- The upload quota is stated differently on two docs pages (usage guide 100 per month verified / 10 unverified; audio page 2,000 per 30 days / 100). Check the dashboard before planning bulk uploads.

**Safe way to find sounds:** take only numeric audio ids and never insert a model. `AssetService:SearchAudioAsync(AudioSearchParams)` in Studio, or
`GET https://apis.roblox.com/toolbox-service/v2/assets:search?searchCategoryType=Audio&query=<text>&userId=<id>&maxPageSize=<n>`
(worked without a login in my test). Creator ids: Pro Sound Effects **7462895450**, Roblox **1**.

Candidates (metadata only; **nobody has listened to them**, and playback in this experience is untested):

| Beat | Ids |
|---|---|
| Shell crack, about 1 s | 9113959343, 9113959332, 9113959071, 9113959737, 9113958797; 9113958649 (2 s) |
| Heavy shell break | 9120490790 (1 s), 9120490666 (2 s) |
| Wobble | 9112752910, 9112752692 |
| Heartbeat-like pulse | 9119855716 (3 s) |
| Build-up | 9125805579 (1 s whoosh), 9126102694 (3 s time warp) |
| Burst | 9125404320, 9125402735 (3 s), 9126088284 (2 s sub), 9116329927 (2 s) |
| Reveal chime | 9116394545 (1 s), 9116395089, 9116394876 (2 s), 9116395085 (4 s) |
| Big rarity | 9116427328 (5 s), 9116427346 (8 s), 9120113574 (3 s) |
| Glass / pop | 9114590297, 9113263649 |
| UI (Roblox account) | 15674975792, 15675028888 (whoosh); 15675059323, 15675032796 (click); 15675055424 (pop) |

---

## 5. Timing and VFX

- **One clock.** Add up `dt` in one `BindToRenderStep` and compute every pose as a function of `t`. Skip = set `t` to the reveal beat and evaluate once. Fire one-off events by index so none runs twice. [REC]
- `TweenService` is fine for UI. A second tween on the same property cancels the first. [DOC] https://create.roblox.com/docs/reference/engine/classes/TweenService
- Move many parts with `Workspace:BulkMoveTo()`; already used at `EggGambleStage.luau:361`. Frame budget at 60 FPS is 16.67 ms.
- `ParticleEmitter:Emit(n)` works with `Enabled = false`; call `Clear()` on skip. An old report says `Emit` right after parenting emits nothing until the next frame. [COMM] https://devforum.roblox.com/t/particle-emitters-must-yield-after-being-parented-before-using-emit/34752 (still true today: UNVERIFIED). Build the stage at least a frame early either way.
- Beam: segment count is kept at every quality level, so keep it low; N colour keypoints need at least N-1 segments. Trail: `Clear()` and `MaxLength`. [DOC]
- Highlight: **255 per client**, disabled ones count, extra ones are silently ignored. The first costs up to **1 ms of GPU time on mobile**, more as it covers more of the screen. Adding or removing one rebuilds geometry, so create it once and animate its properties. [DOC] https://create.roblox.com/docs/effects/highlighting
- PostEffects under `Workspace.CurrentCamera` affect only that player, do not touch UI, and may be missing at low quality. [DOC] https://create.roblox.com/docs/environment/post-processing-effects . Do flashes and fades with a UI Frame, and never let readability depend on Bloom.
- Lighting: client changes stay local, but `BiomeLightingController` owns Lighting here (comment near `EggGambleController.luau:276`). Leave Lighting alone; use a backdrop dome and a camera-parented ColorCorrection.

---

## 6. Paid random items

Sources: [DOC] https://create.roblox.com/docs/production/monetization/paid-random-items , https://about.roblox.com/community-standards

- Covers anything random bought **directly or indirectly with Robux**: eggs paid with purchasable currency, luck boosts, pity, fusing.
- **Before purchase**, show every outcome with a numeric percentage, adding up to exactly 100 %. A long list may sit behind a button labelled "Info" or "Details"; a bare (i) icon is not enough. Update the numbers while a luck boost is active. No worthless outcomes.
- Rewards earned free need no odds disclosure. If eggs can be bought with a currency that is also sold for Robux, treat them as paid.
- Random items cannot be rewards for video ads.
- `PolicyService:GetPolicyInfoForPlayerAsync(player).ArePaidRandomItemsRestricted`, in a `pcall`. Restricted players need a free path, a fixed order, a direct purchase, or no offer. `IsPaidItemTradingAllowed` governs trading. Declare it in the maturity questionnaire.
- **The reveal card after the roll has no odds requirement**, and showing odds there does not replace showing them before. If the card shows "1 in N", use the same figures as the pre-purchase list, luck included. (My reading; the page does not mention result screens.)
- [LOCAL] `src/server/Services/PolicyGateService.luau:109` already does the check and treats unknown as restricted. New egg purchases should go through it.

[LOCAL] In `SpaceEggConfig` the weights 500/300/130/50/18/2 are the **six pets inside each egg** (out of 1,000): 50 / 30 / 13 / 5 / 1.8 / 0.2 %. A separate roll decides which egg the player gets (`SkyBiomeConfig.GetRewardLadder`, driven by `UpgradeChance`, which includes luck, `SkyBiomeConfig.luau:427-441`). A "1 in N" on a card must say which of the two rolls it describes. If a luck boost is ever sold for Robux, the ladder odds must be shown with the boost included.

---

## 7. UX

- **Reduced motion:** `GuiService.ReducedMotionEnabled`, readable from scripts. Also `PreferredTransparency` and `PreferredTextSize`. [DOC] https://create.roblox.com/docs/production/publishing/accessibility . When on: no shake, no FOV punch, no flashes, short cross-fades. [LOCAL] The space reveal reads it; `EggHatchOverlayController.luau` does not.
- **Input type:** `UserInputService.PreferredInput` returns KeyboardAndMouse, Gamepad, Touch or **MicroGamepad** (TV remote), with a changed signal. It replaces `TouchEnabled` checks. Good example: `src/client/UI/RunActions.luau:47-109`.
- **ScreenInsets:** `None` for full-screen backdrops without buttons, `CoreUISafeInsets` for anything clickable. Use two ScreenGuis, as `EggGambleView.luau:99` and `:107` already do.
- **Touch size:** Roblox publishes no number, only thumb-zone advice. Apple 44x44 pt, Material 48x48 dp, WCAG 2.5.8 24 px minimum, 2.5.5 44 px. https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html . [REC] Skip button at least **48 px high, about 120 px wide**, bottom right.
- `GuiService.TouchControlsEnabled = false` hides the thumbstick and jump button during the show. Put it back in `restore()`.

### Skip button
`ContextActionService` is being phased out; the Input Action System replaces it. [DOC] https://create.roblox.com/docs/input/input-action-system
- `InputContext` with high `Priority` and `Sink = true`, enabled only during the show.
- A Bool `InputAction` "Skip" with separate `InputBinding`s: gamepad `ButtonB`, a keyboard key, and one whose `UIButton` is the skip button. A binding that has a `KeyCode` ignores `UIButton`, so do not combine them.
- Listen to `InputAction.Pressed`. Show the key with `UserInputService:GetImageForKeyCode()`.
- `Sink` blocks lower contexts only for the keys that are bound.
- On the result card set `GuiService.SelectedObject` to the main button and restore the old value on close.

[LOCAL] The incubator overlay has no real skip: backdrop and button only react once `canDismiss` is true (`EggHatchOverlayController.luau:847-851`, `:1043-1047`). Queued hatches skip the egg phase automatically (`:477`). The wait is 0.34 + 1.78 + 0.68 = 2.8 s by the constants at `:64-66`.

---

## 8. EditableMesh and generators

### EditableMesh at runtime
Sources: [DOC] https://create.roblox.com/docs/reference/engine/classes/EditableMesh , [STAFF] https://devforum.roblox.com/t/client-beta-in-experience-mesh-image-apis-now-available-in-published-experiences/3267293
- **Works in published games only after a switch is turned on** ("Enable Mesh / Image APIs" in the Creator Dashboard, or the Security page of Experience Settings). The owner must be **13+ and ID-verified**; for a group, the group owner.
- Limits: 60,000 vertices, 20,000 triangles. Client memory has a strict per-device budget with no published number; creation returns nil when it runs out. Nothing replicates between server and client.
- Verdict: **do not use it as the plan for missing asset ids.** It depends on an account setting, can fail on exactly the weak phones that matter, and would put all mesh data into ReplicatedStorage. Fallback when an id is missing: a simple egg/pet built from Parts.

### generate_mesh / generate_animation
- `generate_mesh`: textured mesh, 12 to 20,000 triangles, up to 8 named parts.
- `generate_animation`: **R15 humanoids only** (R6 is upscaled). Useless for eggs and four-legged or blob pets. Every run through an external MCP **publishes a permanent Animation asset** to the user's or group's inventory. Do not run it as a test.
- In-game `GenerationService` calls are server-only, rate limited and moderated.
- Ownership of generated output: UNVERIFIED. The AI terms page returned HTTP 403. Roblox's forum guidance says copyright in AI output is unsettled and you keep rights in your own substantial changes. https://devforum.roblox.com/t/protecting-intellectual-property-when-using-generative-ai/2881851
- [REC] Stay with Sculta for models and animate in code.

---

## 9. Not verified

1. Highlight inside ViewportFrame.
2. Any staff statement on particles/beams/trails/lights in ViewportFrame (community only).
3. Exact scale, yaw and position of *our* packs after upload. **Upload one pack first and check it before the other nine.**
4. `COLOR_0` through Open Cloud, and its colour space.
5. Whether `CameraType` always resets on respawn.
6. Whether `Emit` right after parenting still fails.
7. How several PostEffects of the same type combine.
8. `PreloadAsync` with `AudioPlayer`.
9. Legacy `rbxasset://sounds` names.
10. All sound candidates: not listened to, not played in this experience.
11. EditableMesh memory budget.
12. Ownership clause for generated output.
13. `StreamingEnabled` in the live place.
14. The hatch budget table: a proposal, not measured on a phone.
15. Audio upload quota (the docs contradict each other).
