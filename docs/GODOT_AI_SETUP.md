# Godot AI: Claude edits the open Godot editor (developer tool)

Owner, 2026-12-05. [hi-godot/godot-ai](https://github.com/hi-godot/godot-ai) (MIT) is an editor add-on plus an MCP server. With the project open in the Godot editor and the plugin enabled, Claude Code gets tools to inspect and edit scenes, nodes, properties, scripts, materials, animation, project settings, run the game and read its log and screenshots. It is a **developer tool**: nothing of it ships in the game.

## One-time setup (per machine)

```bash
tools/setup_godot_ai.sh
```

Safe to re-run. It:

| Step | What |
|---|---|
| uv | `pip install --user uv==0.13.13` (the same pin as `setup_blender.sh`) |
| Add-on | downloads `godot-ai-v4-plugin.zip` from the v4.5.0 release, checks its SHA-256 against the hard-coded one (`742ab937…8a8e`), extracts to `addons/godot_ai/` (git-ignored). Re-running re-extracts only if the folder isn't the pinned version, which undoes a dock self-update |
| Telemetry | sets the user variable `GODOT_AI_DISABLE_TELEMETRY=true` (the editor spawns its own server, which reads the editor's environment); also in the MCP registration's `env` and as `--disable-telemetry` |
| MCP | `claude mcp add-json godot-ai … --scope user`: the add-on's own pinned `uvx … godot-ai==4.5.0 godot-ai attach --port 8000 --ws-port 9500 --disable-telemetry`, so the dock shows it as configured |

It does **not** enable the plugin and never edits `project.godot`.

## Using it

1. Restart Godot and Claude Code (they must be started after the setup to see the telemetry variable and load the MCP tools).
2. Open the project in the editor: **Project > Project Settings > Plugins > Godot AI > Enable**.
3. Claude's `godot-ai` tools now work on the open editor.

### Never commit what enabling writes

Enabling the plugin writes `autoload/_mcp_game_helper` and a `res://addons/godot_ai/plugin.cfg` entry into the **shared** `project.godot`. Committed, they break CI, every export and every machine without the add-on. Before you commit: `git checkout project.godot` (or remove those two lines by hand). `tools/check_assets.sh` (part of `check.sh` and CI) fails if `project.godot` mentions `godot_ai` or `_mcp_game_helper`. If you also changed project settings on purpose, edit the two lines out instead of checking the file out.

Exports are protected twice: every preset's `exclude_filter` has `addons/godot_ai/*`, the add-on's own export plugin strips its autoload from the pack, and `tools/check_pack.sh` fails if anything of it is in a pack.

## What it can do (so you know what you are enabling)

It runs **arbitrary editor operations** on request from the MCP client: create, edit and delete scenes, nodes, resources and project files (filesystem writes inside the project), write and attach scripts, change project settings, input map and autoloads, compile and run GDScript in the editor and inside the running game, play and stop the game and type input into it. Only a client you registered can ask (localhost, token-authenticated WebSocket); but treat the open editor like a shell in the project while it is enabled. Disable the plugin when you don't need it.

## Network and telemetry

- Server and editor talk on 127.0.0.1 only (HTTP 8000, WebSocket 9500). Other machines are refused unless an `allow_remote_hosts` setting is added: don't.
- Telemetry (anonymous usage events to a Cloud Run endpoint) is **on by default upstream** and **off here**. If you ever see it re-enabled in the dock's settings, switch it off.
- On editor start the add-on makes one read-only request to `api.github.com` for the latest release. There is no switch for it. It only offers an **Update** button: don't press it (this repo pins 4.5.0; updating is a reviewed change to `tools/setup_godot_ai.sh` and `docs/DEPENDENCIES.md`).
- `uvx` fetches the pinned server from PyPI the first time.

## Gotchas

- Port 8000 or 9500 already in use (another Godot AI editor): the add-on adopts a server it can authenticate to, otherwise it reports the clash in the dock.
- In headless mode the plugin disables itself (`GODOT_AI_ALLOW_HEADLESS=1` overrides, for experiments only).
- `uvx` lives in your Python user Scripts folder; if the dock says "no server found", add it to PATH or press Configure in the dock (check the command it writes still carries the three telemetry settings).
- Local tools (`tools/lint.sh`, `tests/`, `tools/i18n/extract.py`) walk `scripts/`, `tests/`, `tools/` and `scenes/` only, so the add-on's 333 files don't affect them. Its `class_name`s don't collide with ours (checked).

## Remove

```bash
tools/setup_godot_ai.sh --remove      # deletes addons/godot_ai/, the MCP registration, the user variable
git checkout project.godot            # if you had enabled the plugin
```

Optionally delete the `godot_ai/*` editor settings (Editor > Editor Settings) and, if you want the cached server gone, `uv cache clean godot-ai`.
