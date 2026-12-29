---
trigger: model_decision
description: Load when creating, modifying, validating, or importing 3D models, hard-surface props, weapons, architecture, Sculta scripts, GLB assets, or Blender finishing scripts for Roblox Studio.
---

# 3D Asset & Sculta Pipeline for Roblox

1. **MANDATORY Sculta-First Tool Selection**:
   - **ALL AI agents MUST use Sculta FIRST** (`assets/sculta/*.sculta` → `assets/models/*.glb`) for every hard-surface prop, lobby landmark, shop booth ornament, egg pedestal, spin wheel, server boost totem, fuse machine, VIP archway, trophy podium, weapon, shoe, gadget, and stylized geometric pet/egg!
   - Do **NOT** default to plain primitive Roblox Parts or slow Blender scripts for hard-surface/stylized hero props when Sculta can generate watertight beveled geometry in milliseconds.
   - Reserve Blender strictly for organic characters, faces, clothing folds, UV texture painting, or skeletal/rigged animations.
2. **Sculta Authoring Standards**:
   - Always evaluate in `--strict` mode (`strict=true` in MCP) to guarantee watertight (`WT=ok`, `NM=0`, `B=0`) manifold geometry.
   - Assign named material slots explicitly with `mat("slot_name", ...)` (e.g., `mat("metal", ...)`, `mat("grip", ...)`, `mat("emissive", ...)`) so Blender and Roblox preserve clean material boundaries.
   - Always render and visually inspect the **4-view PNG studio preview** (`quad` view) and fix proportions/alignment before exporting the final `.glb`.
3. **Roblox Mesh Budget & Standards**:
   - **Triangle cap**: Hard maximum **10,000 triangles** per individual mesh (Roblox Studio MeshPart limit); target **≤ 3,000 triangles** for standard gameplay props.
   - **Scale**: `1 stud = 0.28 meters`. Author dimensions intentionally for Roblox character scale (~5.0 studs / ~1.40 m tall R15 rig).
   - **Orientation & Origin**: Exported `.glb` must be **Y-up**, front facing **-Z** (Roblox forward standard), with origin at the **bottom-center** of the bounding box (`min_y ≈ 0`, `center_x ≈ 0`, `center_z ≈ 0`).
   - **Watertight & clean**: No non-manifold edges, inverted normals, or floating disconnected fragments.
4. **Validation Required**:
   - Export `.glb` into `assets/models/` and always validate with `.agents/skills/sculta-to-roblox/scripts/validate_glb.py` before importing into Roblox Studio.
