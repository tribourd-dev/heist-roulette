---
name: asset-requirement-reporting
description: "Use whenever a Heist Roulette feature needs art, animation or audio that doesn't exist. Assets are produced outside this repo (ComfyUI workflow, artists); never generate them. Trigger on: needs a model, placeholder, texture, sound, animation, icon."
---

# Asset requirement reporting

Add an entry to `docs/ASSET_MANIFEST.md` (link the art issue if one exists) with: name and purpose; where it's used (script, node); dimensions or scale (1 unit = 1 m); orientation (-Z forward, +Y up); pivot; polygon budget; texture resolution and material slots; collision; animation clips and timing; LOD; export format (glTF `.glb`, PNG, OGG/WAV); the placeholder's location; acceptance criteria (how we'll check it in game).

Keep the placeholder working and visibly placeholder. Files go in `assets/` only when delivered (Git LFS; `tools/check_assets.sh`).
