# Multi-contributor Setup Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make `tribourd-dev/heist-roulette` easy for several people, each running their own Claude on their own machine, to set up, verify, coordinate and merge work in parallel.

**Architecture:** Bash tooling in `tools/` (setup, test, smoke test, check) finds Godot through one shared helper. CI runs the same `tools/check.sh`. GUT is copied into `addons/gut/`. `main.tscn`/`game.gd` are split into level, HUD and pause-menu units. `CLAUDE.md`/`CONTRIBUTING.md` and GitHub templates define the claim → branch → PR → self-merge workflow. Labels, milestones and seed issues are created on GitHub last, each confirmed with the user.

**Tech Stack:** Godot 4.7.2 · GDScript · GUT 9.7.1 · bash (Git Bash on Windows) · GitHub Actions (`ubuntu-latest`) · `gh` CLI

**Spec:** `docs/superpowers/specs/2026-11-28-multi-contributor-setup-design.md`

## Global Constraints

- Godot **4.7.2** exactly. Download from `https://github.com/godotengine/godot/releases/download/4.7.2-stable/`, verify against that release's `SHA512-SUMS.txt`.
- Tooling scripts are **bash only**, start with `#!/usr/bin/env bash` and `set -euo pipefail`, and must work in Git Bash (Windows), macOS and Linux.
- Never use `godot --check-only` for verification; it falsely reports `Identifier not found: Network`.
- No machine-specific paths committed. Godot lives outside the repo; `.godot-bin` is gitignored.
- The split (Task 1) is a **pure refactor**: gameplay, HUD text, pause behaviour and visuals unchanged.
- Repo is private on GitHub Free: no branch protection. CI triggers on `pull_request` and `push` to `main`, with a per-ref `concurrency` group that cancels superseded runs.
- Contributors are write-access collaborators. Branch names `NN-short-slug`. Squash merge with `gh pr merge --squash --delete-branch`, only when checks are green **and** the branch is up to date with `main`.
- Every GitHub-side change (labels, milestones, issues) is shown to the user and confirmed before it runs.
- Commit `.uid` files alongside their resources. Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## Review Focus

1. **Smoke test when the client never connects** (port busy, host crashed): must FAIL within its time budget with both logs printed, never hang or pass. → Task 4, Step 3.
2. **Port 7777 already in use** on the dev machine while GUT runs: `host_game` tests use port `17777`, so they don't clash with a running game. → Task 3, Step 2.
3. **`GODOT` set to a wrong-version binary**: `setup.sh` must refuse it with a clear message, not silently use it. → Task 2, Step 4.
4. **Paths with spaces / Windows paths** (`C:\Users\...` in `$LOCALAPPDATA`): convert with `cygpath -u` on Windows and quote every path expansion. → Task 2, Step 4.
5. **Re-running `setup.sh`** on a machine that already has Godot: must not re-download; must still rewrite `.godot-bin` and re-import. → Task 2, Step 4.

## Landing order

- **PR 1** (branch `refactor/split-main-scene`, from `main`): Task 1.
- **PR 2** (branch `setup/multi-contributor`, rebased on `main` after PR 1 merges): Tasks 2–6, plus the spec and this plan.
- **GitHub-side**: Task 7, after PR 2 is on `main`.
- **Task 0** (gh) must happen before PR 1 is opened.

---

### Task 0: Install and authenticate `gh` on this machine

**Files:** none

- [ ] **Step 1:** Ask the user before installing. Then run `winget install --id GitHub.cli -e --accept-source-agreements --accept-package-agreements` (PowerShell).
- [ ] **Step 2:** The user runs `gh auth login` themself (it's their credentials). Verify with `gh auth status` and `gh repo view tribourd-dev/heist-roulette --json name,visibility`. Expected: `"visibility":"PRIVATE"`.

---

### Task 1: Split `main.tscn` / `game.gd` into level, HUD and pause menu (PR 1)

**Files:**
- Create: `scenes/levels/test_room.tscn`: root `Node3D` named `TestRoom`. Move Floor, WallNorth/South/West/East and Crate1–3 here, with their sub-resources (FloorMat/Mesh/Shape, WallMat, WallMeshX/Z, WallShapeX/Z, CrateMat/Mesh/Shape). Keep transforms and node names identical.
- Create: `scenes/ui/hud.tscn` + `scripts/ui/hud.gd`
- Create: `scenes/ui/pause_menu.tscn` + `scripts/ui/pause_menu.gd`
- Modify: `scenes/main.tscn`: replace the `Level` subtree with `[node name="Level" parent="." instance=ExtResource(<test_room>)]`. Add `Hud` and `PauseMenu` instances under `UI` after `MainMenu`. Delete the now-unused sub-resources.
- Modify: `scripts/gameplay/game.gd`: remove `_build_hud()` and the `_hud`/`_crosshair`/`_pause` construction; keep session, spawn, input, focus and `--log` logic.

**Interfaces:**
- Produces:
  - `scripts/ui/hud.gd` (`extends Control`, full-rect, `mouse_filter = IGNORE`): `func set_status(text: String) -> void`, `func set_crosshair_visible(on: bool) -> void`. Builds the status Label and the crosshair ColorRect in `_ready()` with exactly today's values (position `(16, 12)`, font size 18, outline 6 black, crosshair 4×4 at `Color(1,1,1,0.85)`). The HUD root's `visible` stands in for today's `_hud.show()/hide()`.
  - `scripts/ui/pause_menu.gd` (`extends ColorRect`, `Color(0,0,0,0.6)`, full-rect, hidden by default): `signal resume_pressed`, `signal leave_pressed`. Builds the same "PAUSED" box, Resume and Leave buttons.
  - `game.gd` wiring: `@onready var _hud = $UI/Hud`, `@onready var _pause = $UI/PauseMenu`. `_pause.resume_pressed → _set_playing.bind(true)`, `_pause.leave_pressed → Network.leave_game`. `_set_playing` uses `_pause.visible` and `_hud.set_crosshair_visible(playing)`. `_process` calls `_hud.set_status(...)` with the identical format string.
- Follow the existing pattern: tiny `.tscn` with a script that builds its children in code, like `main_menu.tscn`.

Before changing anything, record the baseline (G = Godot console binary, S = scratchpad dir):

- [ ] **Step 1: Baseline screenshots and logs**

```bash
"$G" --path . -- --host --shot="$S/before_host.png"          # window opens ~5 s, then close it
"$G" --headless --path . -- --host --log > "$S/before_host.log" 2>&1 &  # + client: -- --join --bot --log
```
Expected: `before_host.png` exists. Host log shows `Player <id> joined` and the client's changing `[pos]` lines (same as the earlier verification).

- [ ] **Step 2: Create `test_room.tscn` and instance it from `main.tscn`.** Open the project headless with `--import`. Expected: no `ERROR`/`SCRIPT ERROR` lines.
- [ ] **Step 3: Create HUD and pause-menu scenes/scripts and rewire `game.gd`** per the Interfaces block.
- [ ] **Step 4: Re-run Step 1's commands** writing `after_*`. Expected: host+client logs show join and moving positions with no `SCRIPT ERROR`. `after_host.png` looks the same as `before_host.png` when you read both images (HUD text, crosshair, room). Also open a non-headless host, press Esc, and screenshot with `--shot` timing or by hand to confirm the pause panel. Expected: panel with PAUSED / Resume / Leave game.
- [ ] **Step 5: Commit, push, open PR 1**

```bash
git switch -c refactor/split-main-scene main   # untracked spec/plan come along; don't add them, they belong to PR 2
git add scenes/ scripts/ && git commit -m "Split level, HUD and pause menu out of main scene"
git push -u origin refactor/split-main-scene
gh pr create --title "Split level, HUD and pause menu out of main scene" --body "<what/why/verification>"
```
Merge only after the user says so (CI doesn't exist yet), with `gh pr merge --squash --delete-branch`.

---

### Task 2: Godot discovery and setup script

**Files:**
- Create: `tools/lib.sh`, `tools/setup.sh`
- Modify: `.gitignore` (add `.godot-bin`, `.claude/settings.local.json`, `.smoke/`), `.gitattributes` (add `*.sh text eol=lf` and `*.uid text`)

**Interfaces:**
- Produces (`tools/lib.sh`, sourced by every tool):
  - `REPO_ROOT` (absolute repo root, from the script's own location).
  - `GODOT_VERSION="4.7.2"`.
  - `godot_bin` prints a runnable Godot path, resolved from `$GODOT` → contents of `$REPO_ROOT/.godot-bin` → `godot` on PATH. Each candidate must exist and report `4.7.2.stable` in its `--version` output. If none works: print `Godot 4.7.2 not found. Run tools/setup.sh` to stderr and `exit 1`.
- `tools/setup.sh`:
  - OS from `uname -s`: `MINGW*|MSYS*` → windows, `Darwin` → macos, `Linux` → linux.
  - Asset / install dir / binary:
    - windows: `Godot_v4.7.2-stable_win64.exe.zip`, installed to `$(cygpath -u "$LOCALAPPDATA")/Godot/4.7.2`, binary `Godot_v4.7.2-stable_win64_console.exe`
    - macos: `Godot_v4.7.2-stable_macos.universal.zip`, installed to `~/Applications/Godot-4.7.2`, binary `Godot.app/Contents/MacOS/Godot`
    - linux: `Godot_v4.7.2-stable_linux.x86_64.zip`, installed to `~/.local/share/godot/4.7.2`, binary `Godot_v4.7.2-stable_linux.x86_64`
  - If `$GODOT` is set and valid, use it and download nothing. If it's set but invalid, exit 1 with `GODOT=<path> is not Godot 4.7.2`.
  - Otherwise download only if the binary is missing. Verify with `sha512sum` (or `shasum -a 512` on macOS). On mismatch, delete the zip and exit 1.
  - Write the binary path to `.godot-bin`, run `"$bin" --headless --path "$REPO_ROOT" --import`, then print `gh` status: `gh auth status` succeeds → ok; otherwise print install URL `https://cli.github.com` and `gh auth login`. A missing `gh` is a warning, not a failure.

- [ ] **Step 1: Write `tools/lib.sh` and `tools/setup.sh`** per the above. Run `chmod +x` and `git update-index --chmod=+x` on both.
- [ ] **Step 2: Fresh-path run.** `GODOT= tools/setup.sh`. Expected on this machine: it downloads into `%LOCALAPPDATA%/Godot/4.7.2`, the checksum is OK, `.godot-bin` is written, the import finishes, and the gh status prints.
- [ ] **Step 3: Re-run.** `tools/setup.sh`. Expected: no download (prints that 4.7.2 is already installed), finishes in under ~15 s.
- [ ] **Step 4: Review Focus checks**
  - `GODOT=/c/Users/Wiley/Desktop/Godot_v4.4.1-stable_win64.exe tools/setup.sh` → exit 1, message names the path and says it's not 4.7.2.
  - `GODOT="/c/Development/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe" tools/setup.sh` → no download; `.godot-bin` holds that path.
  - `bash -c 'source tools/lib.sh; godot_bin'` prints a path; with `.godot-bin` temporarily renamed and no `$GODOT`, it prints the "Run tools/setup.sh" error and exits 1.
- [ ] **Step 5: Commit** `tools/lib.sh tools/setup.sh .gitignore .gitattributes` with message `Add cross-platform Godot setup script`.

---

### Task 3: GUT, testable dev-arg parsing, `--quit-after`, `tools/test.sh`

**Files:**
- Create: `addons/gut/` (GUT **v9.7.1**, the `addons/gut` folder from the release zip only), `.gutconfig.json`, `tests/unit/test_network.gd`, `tools/test.sh`
- Modify: `project.godot` (add `[editor_plugins] enabled=PackedStringArray("res://addons/gut/plugin.cfg")`), `scripts/autoload/network.gd`
- Remove: `addons/.gitkeep`, `tests/.gitkeep` if present

**Interfaces:**
- Produces (`network.gd`):
  - `static func parse_dev_args(args: PackedStringArray) -> Dictionary` returns keys `host: bool`, `join: String` (`""` if absent; `"127.0.0.1"` for bare `--join`), `bot: bool`, `log: bool`, `shot: String` (`""` if absent), `quit_after: float` (`0.0` if absent).
  - `apply_dev_args()` calls `parse_dev_args(OS.get_cmdline_user_args())`, sets `dev_bot`/`dev_log_positions`, schedules the screenshot if `shot != ""`, and if `quit_after > 0` waits that many seconds then calls `leave_game()` and `get_tree().quit()`. Then `host` → `host_game()`, else `join != ""` → `join_game(join)`.
  - Doc comment at the top of the file lists `--quit-after=SECONDS`.
- `.gutconfig.json`: `{"dirs": ["res://tests/unit/"], "include_subdirs": true, "prefix": "test_", "should_exit": true, "log_level": 1}`.
- `tools/test.sh`: sources `lib.sh`, runs `"$(godot_bin)" --headless --path "$REPO_ROOT" --import`, then `"$(godot_bin)" --headless --path "$REPO_ROOT" -s addons/gut/gut_cmdln.gd -gconfig=.gutconfig.json`, and passes through GUT's exit code (non-zero on any failing test).

- [ ] **Step 1: Copy GUT v9.7.1** (`https://github.com/bitwes/Gut/archive/refs/tags/v9.7.1.zip`, extracted into its own scratch dir, then only `addons/gut` copied in). Enable it in `project.godot`. Write `.gutconfig.json` and `tools/test.sh`.
- [ ] **Step 2: Write failing tests** in `tests/unit/test_network.gd` (`extends GutTest`). After each test that hosts, call `Network.leave_game()`.

```gdscript
func test_parse_empty():
	var a = Network.parse_dev_args(PackedStringArray())
	assert_eq(a, {"host": false, "join": "", "bot": false, "log": false, "shot": "", "quit_after": 0.0})
func test_parse_bare_join_defaults_to_localhost():
	assert_eq(Network.parse_dev_args(PackedStringArray(["--join"])).join, "127.0.0.1")
func test_parse_join_with_ip():
	assert_eq(Network.parse_dev_args(PackedStringArray(["--join=10.0.0.5"])).join, "10.0.0.5")
func test_parse_flags():
	var a = Network.parse_dev_args(PackedStringArray(["--host", "--bot", "--log", "--shot=x.png", "--quit-after=12.5"]))
	assert_true(a.host); assert_true(a.bot); assert_true(a.log)
	assert_eq(a.shot, "x.png"); assert_eq(a.quit_after, 12.5)
func test_offline_by_default():
	assert_false(Network.is_online())
func test_host_and_leave_emit_session_signals():
	watch_signals(Network)
	assert_eq(Network.host_game(17777), OK)
	assert_signal_emitted(Network, "session_started"); assert_true(Network.is_online())
	Network.leave_game()
	assert_signal_emitted(Network, "session_ended"); assert_false(Network.is_online())
func test_host_on_busy_port_fails_cleanly():
	assert_eq(Network.host_game(17777), OK)
	var second := ENetMultiplayerPeer.new()
	assert_ne(second.create_server(17777, 1), OK)
	Network.leave_game()
```
Note: `test_host_and_leave_emit_session_signals` and `test_host_on_busy_port_fails_cleanly` replace the autoload's `multiplayer` peer while the main scene isn't loaded. GUT runs with no main scene, so `game.gd` listeners aren't connected. That's expected.

- [ ] **Step 3: Run** `tools/test.sh`. Expected: FAIL, `parse_dev_args` not found (the 4 parse tests fail; the others may pass).
- [ ] **Step 4: Implement** `parse_dev_args`, the new `apply_dev_args` and `--quit-after` per Interfaces.
- [ ] **Step 5: Run** `tools/test.sh`. Expected: all 7 pass, exit code 0. Then break one assertion on purpose, confirm a non-zero exit, and revert it.
- [ ] **Step 6: Clean quit check.** Run `"$G" --headless --path . -- --host --quit-after=3`. Expected: exits by itself in ~3 s, exit code 0, no `BUG: Unreferenced static string` or `leaked at exit` lines. If GUT's own exit causes leak noise, that's acceptable; game runs must be clean.
- [ ] **Step 7: Commit** `addons/gut .gutconfig.json tests tools/test.sh project.godot scripts/autoload/network.gd` with message `Add GUT, unit tests, testable dev args and --quit-after`.

---

### Task 4: Headless multiplayer smoke test and `tools/check.sh`

**Files:**
- Create: `tools/smoke_test.sh`, `tools/check.sh`

**Interfaces:**
- Consumes: `godot_bin`, `REPO_ROOT` (Task 2); `--quit-after`, `--host`, `--join`, `--bot`, `--log` (Task 3). Log formats from the current code: client `[menu] Connected! My id: <N>`, host `[menu] Player <N> joined`, host `[pos] me=1 player=<N> at (<x>, <z>) yaw=<deg>`.
- `tools/smoke_test.sh`:
  - Logs go to `$REPO_ROOT/.smoke/` (`host.log`, `client.log`), recreated on each run.
  - Host: `--host --log --quit-after=14` in the background. Wait 2 s. Client: `--join --bot --log --quit-after=10`. Each wrapped in `timeout 25` as a safety net only. Wait for both.
  - Checks, each printing `PASS`/`FAIL <reason>`:
    1. client log matches `Connected! My id: ([0-9]+)` (capture N);
    2. host log contains `Player N joined`;
    3. host log has ≥ 2 **distinct** `player=N at (x, z)` coordinate pairs;
    4. neither log contains `SCRIPT ERROR` or `Parse Error`.
  - Any FAIL: print both logs in full, exit 1. All PASS: exit 0.
- `tools/check.sh`: runs `tools/test.sh` (which imports), then `tools/smoke_test.sh`. Stops at the first failure and ends with `CHECK PASSED` or `CHECK FAILED: <step>`.

- [ ] **Step 1: Write both scripts** and make them executable (`chmod +x` + `git update-index --chmod=+x`).
- [ ] **Step 2: Run** `tools/smoke_test.sh`. Expected: 4 × PASS, exit 0, done in < 20 s. Run it 3 more times; all must pass (flakiness check).
- [ ] **Step 3: Failure path (Review Focus 1).** Start a blocker on the port: `"$G" --headless --path . -- --host --quit-after=30 &`, then run `tools/smoke_test.sh`. Expected: exit 1 within ~25 s, a FAIL line, both logs printed. Kill the blocker afterwards.
- [ ] **Step 4: Run** `tools/check.sh`. Expected: ends with `CHECK PASSED`, exit 0.
- [ ] **Step 5: Commit** `tools/smoke_test.sh tools/check.sh` with message `Add headless multiplayer smoke test and check script`.

---

### Task 5: CI workflow

**Files:**
- Create: `.github/workflows/ci.yml`

**Interfaces:**
- Consumes: `tools/setup.sh` (its linux branch, installing to `~/.local/share/godot/4.7.2`), `tools/check.sh`.
- Workflow `name: ci`, job id `check`:
  - `on: pull_request` and `push: branches: [main]`
  - `concurrency: { group: ci-${{ github.ref }}, cancel-in-progress: true }`
  - `runs-on: ubuntu-latest`, `timeout-minutes: 15`
  - steps: `actions/checkout@v4` → `actions/cache@v4` on `~/.local/share/godot/4.7.2` keyed `godot-4.7.2-linux` → `bash tools/setup.sh` → `bash tools/check.sh` → on `failure()`, `actions/upload-artifact@v4` with name `smoke-logs` and path `.smoke/`.

- [ ] **Step 1: Write `ci.yml`.**
- [ ] **Step 2: Commit and push** `setup/multi-contributor`, then open PR 2 as a **draft** (`gh pr create --draft`). Read the result once with `gh pr checks --watch`. Expected: `ci / check` passes. If it fails, `gh run download` the `smoke-logs` artifact, fix, and push. (Godot headless on Linux CI needs no display. If the import errors about audio, add `--audio-driver Dummy` to the tool invocations.)

---

### Task 6: Contributor docs and GitHub templates

**Files:**
- Create: `CLAUDE.md`, `CONTRIBUTING.md`, `.github/ISSUE_TEMPLATE/task.yml`, `.github/ISSUE_TEMPLATE/bug.yml`, `.github/ISSUE_TEMPLATE/config.yml` (`blank_issues_enabled: false`), `.github/pull_request_template.md`
- Modify: `README.md`

Content is fixed by spec §7–8. Keep `CLAUDE.md` under ~80 lines, imperative. It must contain, verbatim in substance:
- Setup: `tools/setup.sh`. Before every PR: `tools/check.sh` must print `CHECK PASSED`. Never use `--check-only`.
- Dev flags table including `--quit-after=SECONDS` and `--shot=PATH`.
- Workflow: claim an unassigned issue (`gh issue edit N --add-assignee @me` + comment) → branch `NN-short-slug` from fresh `main` → PR body `Closes #NN` → CI green → self-merge.
- Merge rule: only when `gh pr checks` is all green **and** the branch is up to date with `main` (otherwise rebase, push, wait). `gh pr merge --squash --delete-branch`. Never merge red/pending, never push or force-push `main`.
- Main-is-red rule: fixing it comes first; the breaking author reverts via PR.
- Collision rules: don't take assigned issues; stay inside your issue's files or say so in the PR; new features get their own scene/script (don't grow `main.tscn`/`game.gd`); commit `.uid` files; for `.tscn` conflicts, prefer redoing the change in Godot over hand-merging.
- Conventions: tabs, typed GDScript, `##` doc comment at the top of each script, host-authoritative game state, UI built in code or small scenes. Map of `scenes/levels`, `scenes/ui`, `scripts/*`, `tools/`, `tests/unit/`.

`CONTRIBUTING.md`: the human version, covering prerequisites (Git for Windows/Git Bash, `gh` + `gh auth login`), setup, local multiplayer (Customize Run Instances), the same workflow and merge rule, and a note that branch protection can't be enforced on a private Free repo (turn it on if the repo is upgraded or made public).

Templates: `task.yml` fields Goal (required), Done when (required), Files/area likely touched, Milestone (dropdown M2–M6). `bug.yml` fields Steps, Expected, Actual, Logs. PR template: `Closes #`, What changed, How verified (`- [ ] tools/check.sh passed`), Screenshots (if visual).

README: remove `D:\heist-roulette`; "Getting started" = clone → `tools/setup.sh` → open with the editor; link `CONTRIBUTING.md`; CI badge `![ci](https://github.com/tribourd-dev/heist-roulette/actions/workflows/ci.yml/badge.svg)`; update the Layout block for `scenes/levels`, `scenes/ui`, `tools/`; add `--quit-after` and `--shot` to the flags table.

- [ ] **Step 1: Write the files.**
- [ ] **Step 2: Check** every command in `CLAUDE.md`/`CONTRIBUTING.md`/README exists (paths, flags, script names). `grep -rn "D:\\\\" README.md` returns nothing. YAML templates parse: `python -c "import yaml,sys;[yaml.safe_load(open(f)) for f in sys.argv[1:]]" .github/ISSUE_TEMPLATE/*.yml`.
- [ ] **Step 3: Commit** with message `Add contributor docs, CLAUDE.md and GitHub templates`. Add the spec and this plan in the same push (`docs/superpowers/`). Push, wait for CI green, mark PR 2 ready. Merge per the CLAUDE.md rule after the user approves.

---

### Task 7: GitHub-side setup (after PR 2 is on `main`)

**Files:** none (github.com via `gh`)

- [ ] **Step 1: Show the user** the full list below and get a yes. Apply any edits they make.
  - Labels: `area:network`, `area:gameplay`, `area:ui`, `area:level`, `area:tooling`, `good first task` (`bug` already exists by default).
  - Milestones: `M2 Core heist`, `M3 The Roulette`, `M4 Procedural vaults`, `M5 Meta progression`, `M6 Steam + Demo`. Descriptions are the "Done when…" text from `docs/DESIGN.md` §8.
  - M2 issues (task template shape: Goal / Done when / Files): player interaction system (`area:gameplay`); loot bags (carry/drop/throw, host-authoritative); guard patrol + vision cone; alarm system; escape van + timer; win/lose flow + result screen (`area:ui`); hand-made vault level scene (`area:level`).
- [ ] **Step 2: Create** with `gh label create`, `gh api repos/tribourd-dev/heist-roulette/milestones -f title=... -f description=...`, and `gh issue create --label ... --milestone ...`.
- [ ] **Step 3: Verify** with `gh issue list --milestone "M2 Core heist"`, which should list 7 issues with labels, and `gh label list`.
