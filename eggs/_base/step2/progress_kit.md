# Progress of the world kit (environment artist)

Folder: `eggs/_base/world/`. Build: `python eggs/_base/world/build.py [names] [--no-pack]` (writes build/*.glb and packs World).
Pictures: `python eggs/_base/world/shots.py look <names>` or `shots.py <scene>` (scenes.py: ground, glass, glow, eye, limbs, trailer),
result in `eggs/_base/world/captures/`. Sources: `w_*.sculta` + recipe in `paint.py`, mosaics in `mosaic.py`, flat glowing things in
`discs.py`, giants in `giants.py`, formula shapes in `land.py`, helpers in `kit.py`.

## Done, looked at, packed (all 31 models of the kit)
All inside the limits: set pieces up to 1,500 triangles and 3 meshes, giants up to 9,000 and 14.

## Facts for engine and kits
- w_ground: p01 is the middle, then ring by ring (p02-p07, p08-p18, p19-p34, p35-p56), in a ring counter-clockwise seen from above,
  beginning at -Z. Joint = middle of the plate, half a plate below its top
- w_under (part disc, glow), w_far (part ring): both have their top at height 0, the engine puts them lower (tested: -1.4 and -0.12)
- w_dummy: 15 R15 parts, root LowerTorso, left arm at -X as in a real rig
- w_shards: s01 (at the impact) .. s46 (outside), kind glass, middle of the picture = origin, stands upright, faces -Z.
  w_line: part line, glow, lies 0.03 in front of the shards (same coordinates)
- Origin in the middle: w_rift, w_hole, w_galaxy, w_eye, w_moon, w_planet, w_shards, w_line. w_island: grass top at height 0, rock below.
  Everything else stands on height 0
- w_rift: rim, inside, edgeT, edgeB. Flaps open with edgeT pitch -60 and edgeB pitch +60
- w_hole: discA (inside), discB, discC, ring (photon ring), ball. Turn the discs around Y with different speeds
- w_galaxy: armA, armB, armC, core. Lies flat, visible from below too
- w_eye: ball > iris > pupil, shine, lidT, lidB. The file has the lids open; lidT pitch -48 and lidB pitch +38 shut it.
  PartScale pupil (0.35, 1.25, 1) makes a slit. Look around: turn "ball"
- w_hand is a left hand (thumb on the left of the screen, +X), w_hand_r a right hand. Parts palm, thumbA/B, indexA/B, middleA/B, ringA/B,
  littleA/B. Fist: fingers A pitch -72 and B pitch -85, thumbA (yaw 28, pitch -28), thumbB pitch -45; 40 % of it is a claw
- w_tentacle: seg1 (foot) .. seg8 (tip), a chain, stands straight up with the suckers to the viewer
- w_gear turns around its joint (0, 6.1, 0)
- Tint: Color/Amount for the whole model also colours lava (w_volcano), windows (w_tower), foam (w_wave), wood and leaves alike.
  Trees, w_palm, w_wave, w_volcano, w_tower, w_island look best without a tint or with PartTint. Crystals, spires, rocks, arches,
  columns, gears, bare trees and grass are made for a tint
- Glow parts hold their colours already for Neon (kit.to_neon): white stays white. No second conversion is needed

## Skies (DONE): tools/sky.py
Nine styles, 12 gores g01..g12 (counter-clockwise from above, g01 at -Z), up to 7,900 triangles. Recipe and all settings: top of sky.py.
Pictures: `python eggs/_base/tools/sky.py <egg> [dome ...]` -> captures/sky_<dome>.png. Examples: world/captures/sky_styles.jpg.
- Clouds, rays, suns, water cells, lines and stars are own pieces up to 14 % nearer than the radius, cut at the seams. With radius 150 keep
  everything within 125 studs of the middle, or a cloud of the sky can hide it
- Many clouds (amount above 1) get fewer corners by themselves; the triangle limit always holds
- Building one takes 5 to 40 s, after that it comes from a cache in the temp folder

## Changes in shared tools (for the tools agent)
- pack.py: category "base" (6,000 triangles, 60 meshes) for the files in `"base": [...]` of pack.json, used by the pack World only
- pack.py: domes_of() reads "dome" and every entry of "domes"; with a "style" it calls sky.py (category "gores": 8,000 triangles, 12 meshes),
  without one it makes the old plain dome. Lines for "domes" in the text at the top. README.md still says 1 mesh for a sky dome: please change it to 12

## Wishes to the tools agent
- bl_scene.load_meshes shows the painted colours of glow meshes too dark, because the file holds Neon set values. For kind "glow":
  `col = np.interp(col * 0.52, NEON_IN, NEON_OUT)  # from_neon` (world/shots.py does this itself until the word from_neon is in that file)

## Not tested
- Nothing was seen in Studio. No show has used a painted sky yet (Iris, Sweep and Fall with gores), only the pictures of sky.py
