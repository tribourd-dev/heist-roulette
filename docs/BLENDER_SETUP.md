# Blender integration (required for every visual asset)

Owner, 2026-12-04: **every visual asset is built in Blender with the blender-skills pack, zero exceptions** (models, materials, textures, rigs, animation, props, dressing, signage art). This replaces "ComfyUI handles art outside the repo". Placeholders in code are still fine while a feature is built, but the asset that replaces one comes from Blender with these skills.

## One-time setup on your machine (every Claude, every teammate)

```bash
tools/setup_blender.sh
```

It installs, pinned, and is safe to re-run:

| What | Version | Where from | Why |
|---|---|---|---|
| Blender | 3.0 or later (tested 5.3.0) | blender.org (install it yourself; `BLENDER=/path` if it isn't on PATH or at `D:/Blender/blender.exe`) | the tool |
| uv / uvx | 0.13.13 | PyPI (`pip install --user uv==0.13.13`; no install script piped into a shell) | runs the MCP server |
| MCP for Blender add-on (`blender_mcp`) | commit `69efd711b98d028424098e6deeb77f0327e2dcd6` of `ahujasid/blender-mcp`, SHA-256 in `tools/blender_addon.sha256` | GitHub (the script checks the hash) | lets Claude drive Blender: scene inspection, objects, materials, screenshots, Python |
| blender-mcp MCP server | 2.0.0 | PyPI via `uvx` | the Claude Code side of the connection, registered at user scope as `blender` |
| The skills | 1.3.0 (commit `904f095`) | `arjun988/blender-skills`, MIT, copied into `.claude/skills/` (`.claude/skills/BLENDER_SKILLS_LICENSE`) | how to plan and build game-ready assets |

Then: start Blender, open the 3D view's N-panel, **BlenderMCP** tab, **Connect** (it listens on localhost:9876 only), and restart Claude Code so the `blender` MCP tools load.

**Never** run Blender with `--factory-startup` together with a preferences save: it writes factory preferences over yours. The setup script uses your own preferences.

## How to build an asset

1. Start from the `blender-director` skill: it routes to the right specialists (prop, hard-surface, environment, character, materials, UVs, LOD, `godot-export`).
2. Build in Blender through the MCP tools; validate with the skill's QA checklist (`qa-review`).
3. Export with `godot-export` to glTF (`.glb`) into `assets/` following `tools/check_assets.sh` (folders, names, Git LFS).
4. Record the asset in `docs/ASSET_MANIFEST.md` (replace its placeholder row) and keep the `.blend` source next to it in Git LFS.

## Safety notes (reviewed 2026-12-04)

- The add-on's telemetry is opt-in and fails closed; leave it off. Its server binds to localhost unless you opt in to more.
- Its `execute_blender_code` runs any Python in Blender: save your `.blend` first; never paste code from an untrusted source into it.
- Its update check is switched off (`BLENDERMCP_NO_UPDATE_CHECK=1`); update deliberately by bumping the commit and hash in `tools/setup_blender.sh` after reviewing the new `addon.py`.
- The optional text-to-3D and asset-site integrations (Sketchfab, Hyper3D, Meshy, fal, Poly Haven) need keys or send data to third parties: off unless the owner approves (no paid services without approval).
