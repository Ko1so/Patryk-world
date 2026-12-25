---
name: sculta-to-roblox
description: >-
  End-to-end 3D hard-surface production pipeline from Sculta script to validated,
  Blender-polished .glb ready for Roblox Studio 3D Importer. Use when creating or
  updating hard-surface props, weapons, tools, or architectural assets for Roblox.
---

# Sculta to Roblox 3D Asset Pipeline

Follow this exact sequence for every hard-surface prop, weapon, or architectural mesh.

## Step 1: Author the `.sculta` Script
1. Save the source script in `assets/sculta/<asset_name>.sculta`.
2. Use explicit dimensions calibrated to Roblox scale (**1 stud = 0.28 m**, e.g. a 4-stud crate = `1.12 m`).
3. Note coordinate conversion: Sculta is **Z-up** internally and exports glTF `.glb` as **Y-up** (`Z_sculta → Y_gltf`). Place the bottom of the mesh on `z = 0` (e.g. `align_z0(0)`) and center X/Y around `0` so the exported `.glb` origin sits at bottom-center (`min_y ≈ 0`, `center_x ≈ 0`, `center_z ≈ 0`), with the asset front facing `-Z` in glTF (`+Y` in Sculta).
4. Assign named material slots using `mat(...)`, e.g.:
   - `mat("metal", color=(0.55, 0.58, 0.62), metallic=0.85, roughness=0.3)`
   - `mat("grip", color=(0.14, 0.14, 0.16), metallic=0.0, roughness=0.85)`
   - `mat("accent", color=(0.85, 0.25, 0.15), metallic=0.1, roughness=0.45)`

## Step 2: Strict Evaluation & 4-View Visual Inspection
1. Run Sculta in strict mode (via `sculta` MCP `eval(strict=true, view="quad", out=["assets/raw_previews/<asset_name>.png"])` or CLI):
   ```powershell
   Get-Content assets/sculta/<asset_name>.sculta -Raw | sculta eval --strict --render assets/raw_previews/<asset_name>.png
   ```
2. Verify output reports `WT=ok`, `NM=0`, `B=0`. Never use `--no-strict`.
3. Open/inspect `assets/raw_previews/<asset_name>.png` visually (`read_file` on the PNG) and verify silhouette, proportions, grounding (`z0 = 0`), and clean bevels/cutouts. Iterate until clean.

## Step 3: Export `.glb`
Export the verified mesh into `assets/models/<asset_name>.glb`:
```powershell
Get-Content assets/sculta/<asset_name>.sculta -Raw | sculta eval --strict --out assets/models/<asset_name>.glb
```

## Step 4: Validate `.glb` Against Roblox Constraints
Inspect options with `--help`, then validate the exported file (uses Python stdlib only — zero external dependencies):
```powershell
python .agents/skills/sculta-to-roblox/scripts/validate_glb.py --help
python .agents/skills/sculta-to-roblox/scripts/validate_glb.py assets/models/<asset_name>.glb
```
Confirm all checks pass:
- File size within safe limits
- Triangle count `<= 10,000` per mesh (ideally `<= 3,000` for gameplay props)
- Bounding box dimensions reported in meters and Roblox studs (`1 stud = 0.28 m`)
- Origin sits at bottom-center (`min_y ≈ 0`, `center_x ≈ 0`, `center_z ≈ 0`)

## Step 5: Optional Blender Polish (UVs, Auto Smooth, Bevel & PBR Materials)
If Blender is installed (auto-detected from `PATH` or `C:\Program Files\Blender Foundation\*\blender.exe`), run the headless finishing script:
```powershell
python .agents/skills/sculta-to-roblox/scripts/finish_in_blender.py --help
python .agents/skills/sculta-to-roblox/scripts/finish_in_blender.py assets/models/<asset_name>.glb --out assets/models/<asset_name>_final.glb
```
This opens the `.glb` headlessly in Blender, applies Smart UV Project, smooth shading / optional bevel, configures Principled BSDF PBR materials for Sculta's named material slots, and exports the final Roblox-ready `.glb`. Re-run `validate_glb.py` on the finished `.glb` to confirm triangle budget and bottom-center pivot are preserved.

## Scripts
- [validate_glb.py](./scripts/validate_glb.py) — Stdlib-only GLB validator (size, triangle counts, stud dimensions, bottom-center origin).
- [finish_in_blender.py](./scripts/finish_in_blender.py) — Headless Blender UV, smoothing/bevel, and PBR material finisher.
