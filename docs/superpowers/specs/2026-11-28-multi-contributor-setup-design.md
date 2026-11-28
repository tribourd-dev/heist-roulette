# Multi-contributor setup — design

> Date: 2026-11-28 · Status: draft for approval · Branch: `setup/multi-contributor`

## Intent

Heist Roulette will be built by several people, **each on their own machine, each driving their own Claude Code instance**. The only thing they share is the GitHub repo (`tribourd-dev/heist-roulette`). The repo should make it easy for any new contributor, human or Claude:

1. to set up a working dev environment on a fresh machine with one command,
2. to know the project's conventions and how to verify a change *without a human watching two game windows*,
3. to pick work that nobody else is doing, and
4. to land it without breaking `main` or colliding with someone else's in-flight work.

## Goals

- **One-command setup** on Windows (Git Bash), macOS and Linux: downloads Godot 4.7.2, verifies its checksum, and imports the project.
- **Agent onboarding**: a `CLAUDE.md` that Claude reads automatically, with the commands, conventions and workflow, plus a human-facing `CONTRIBUTING.md`.
- **Automated verification** that runs locally and in CI: Godot import, GUT unit tests, and a headless multiplayer smoke test (host + client connect and sync positions).
- **CI on every PR and every push to `main`** (GitHub Actions). The repo is private on GitHub Free, so branch protection **cannot be enforced**. The gate is a firm written rule (agents never merge a red PR), backed by CI on `main`, which catches anything that slips through right away.
- **GitHub Issues as the task board**: milestones M2–M6 exist as GitHub milestones; work is claimed by assigning the issue. Issue and PR templates keep tasks and PRs uniform.
- **Fewer merge hotspots**: split today's `scenes/main.tscn` / `scripts/gameplay/game.gd` so parallel features don't all edit the same files.

## Non-goals

- Gameplay features (M2+), Steam/GodotSteam integration, voice chat.
- Release/export pipelines or build artifacts.
- A custom agent-coordination system (locks, bots, dashboards). GitHub's own features are the coordination layer.

## Anti-goals (failure even if it "works")

- **Ceremony over code**: the process is so heavy that agents spend more effort on templates, labels and checklists than on the game. Templates stay short; rules in `CLAUDE.md` stay few and concrete.
- **Flaky CI**: a smoke test that fails at random teaches everyone to ignore red builds. The smoke test must be deterministic enough to trust, with generous timeouts.
- **Behaviour change**: the scene/script split is a pure refactor. The game must play exactly as it does today.
- **Machine-specific paths** committed to the repo (like the README's current `D:\heist-roulette`).

## Constraints

- Godot **4.7.2**, GDScript. `config/features` says 4.7.
- Windows contributors run scripts through **Git Bash** (ships with Git for Windows and is what Claude Code uses on Windows), so tooling scripts are **bash only**. No parallel PowerShell versions to keep in sync.
- `godot --check-only --script X` falsely reports `Identifier not found: Network` because autoloads aren't loaded. Tooling and docs must not rely on it.
- Killing Godot with `timeout` produces leak/`BUG:` noise at exit, so dev runs need a clean self-quit.
- The repo is **private, on GitHub Free**: no enforced branch protection or rulesets, and Actions has a monthly minutes quota (2,000 Linux minutes). CI must stay fast (cache Godot, cancel superseded runs).
- Contributors are **collaborators with write access**. They push branches to this repo, not forks, and can self-assign issues.
- `gh` isn't installed on the current machine. Each contributor's Claude needs `gh` authenticated to work with issues/PRs, so setup docs cover installing it.

## Approaches considered

| | Approach | Trade-off |
|---|---|---|
| A | **In-repo only**: docs + setup/smoke scripts + a `docs/TASKS.md` board claimed by editing lines | No external services, but the board itself merge-conflicts, stale claims go unnoticed, and checks run only if people remember. |
| **B** | **GitHub-native** (chosen): everything in A except the board, plus GUT, GitHub Actions CI, Issues/Milestones as the board, templates, and a hotspot split | More setup and every machine needs `gh`, but CI is an unskippable gate and Issues shows every agent what's taken. |

**Chosen: B** (picked by the user). With unsupervised agents on separate machines, a check that runs regardless of who pushed and a shared, conflict-free task board matter most.

## Design

### 1. Godot discovery and setup — `tools/setup.sh`

- Detects the OS (`uname`: MINGW/MSYS → Windows, Darwin → macOS, Linux).
- Downloads the matching Godot 4.7.2 build from the official GitHub release, checks it against the release's `SHA512-SUMS.txt`, and extracts it to a per-user location outside the repo:
  - Windows: `%LOCALAPPDATA%/Godot/4.7.2/`
  - macOS: `~/Applications/Godot-4.7.2/`
  - Linux: `~/.local/share/godot/4.7.2/`
- Skips the download if that version is already present. Respects an existing `GODOT` env var pointing at a 4.7.x binary (verified via `--version`) and installs nothing in that case.
- Writes the resolved binary path to **`.godot-bin`** at the repo root (gitignored). On Windows this is the `_console.exe` binary so stdout works.
- Runs a headless `--import` so the `.godot/` cache exists.
- Checks for `gh` and prints install + `gh auth login` instructions if it's missing. It doesn't install `gh` itself.

**Shared helper `tools/lib.sh`**: `godot_bin()` resolves the binary in this order: `$GODOT` env var → `.godot-bin` file → `godot` on PATH. It fails with "run tools/setup.sh" if none works. Every other script sources it.

### 2. Test framework — GUT

- Vendor **GUT** (latest release supporting Godot 4.7) into `addons/gut/`, committed, and enable the plugin in `project.godot`. Vendoring means no extra install step and CI needs no network fetch for it.
- Add a `.gutconfig.json` pointing at `res://tests/`, with `tests/unit/` for unit tests.
- Seed tests that exercise real code today:
  - `Network.is_online()` is false with no peer / an offline peer.
  - `host_game()` emits `session_started`, `is_online()` becomes true, and `leave_game()` emits `session_ended` and goes offline (use a non-default port to avoid clashes).
  - Dev-arg parsing: refactor `Network.apply_dev_args()` so parsing takes an args array (e.g. `parse_dev_args(args: PackedStringArray) -> Dictionary`) and is unit-testable; `apply_dev_args()` keeps reading `OS.get_cmdline_user_args()`.
- **`tools/test.sh`** runs GUT headless and exits non-zero on any failure.

### 3. Headless multiplayer smoke test — `tools/smoke_test.sh`

Turns the manual "two windows" check into a pass/fail command.

- New dev flag **`--quit-after=SECONDS`** (in `Network.apply_dev_args`): the instance calls `get_tree().quit()` after that long, so runs end cleanly with no kill noise.
- The script starts a host (`--host --log --quit-after=N`) in the background, then a client (`--join --bot --log --quit-after=M`), and writes both logs to a temp dir.
- **Pass** when all of these hold:
  - the client log contains `Connected!` and the host log contains `joined`;
  - the host log shows the client's player id with at least two **different** positions, which proves movement replicated;
  - neither log contains `SCRIPT ERROR` or `Parse Error`.
- On failure it prints both logs and exits non-zero. Timeouts are generous (on the order of 10–20 s total) for slow CI runners. A hard `timeout` still wraps each process as a safety net only.

### 4. One-shot check — `tools/check.sh`

Runs import → GUT → smoke test in order, stops at the first failure, and prints a one-line summary. This is "the" command contributors and agents run before opening a PR, and CI runs the same thing.

### 5. CI — `.github/workflows/ci.yml`

- Triggers: `pull_request` (any branch) and `push` to `main`. A `concurrency` group per ref cancels superseded runs to save minutes.
- `ubuntu-latest`. Downloads and checksums Godot 4.7.2 Linux, cached by version, then sets `GODOT` and runs `tools/check.sh`.
- Uploads smoke-test logs as an artifact on failure so the agent that opened the PR can read them with `gh run download`.
- One job, no matrix. Windows/macOS CI is out of scope; `setup.sh` handles those platforms locally.

### 6. Hotspot split (pure refactor)

Today `main.tscn` holds the environment, level geometry, overview camera, spawner and UI root, and `game.gd` builds the HUD, crosshair and pause panel in code alongside session logic. Every M2 feature would touch both.

- **Level → its own scene**: move the `Level` subtree (floor, walls, crates) and its sub-resources into `scenes/levels/test_room.tscn`; `main.tscn` instances it. Future vaults become new level scenes.
- **HUD → its own scene/script**: `scenes/ui/hud.tscn` + `scripts/ui/hud.gd` own the status label and crosshair.
- **Pause menu → its own scene/script**: `scenes/ui/pause_menu.tscn` + `scripts/ui/pause_menu.gd` own the panel and its Resume/Leave buttons. `game.gd` keeps the mouse-capture/session logic and talks to these through small methods/signals.
- `game.gd` keeps session/spawn logic only.
- Verified by: smoke test passes, GUT passes, and a `--shot=` screenshot before and after looks the same.

### 7. Contributor docs

- **`CLAUDE.md`** (root, short, imperative). Contents:
  - First-time setup: `tools/setup.sh`.
  - Before every PR: `tools/check.sh` must pass.
  - Don't use `--check-only`; use `tools/check.sh` or a headless run.
  - The dev flags table, or a link to it.
  - **Workflow**: pick an unassigned issue → `gh issue edit N --add-assignee @me` + a short comment → branch `NN-short-slug` from latest `main` → small focused commits → PR whose body says `Closes #NN` → CI green → **Claude merges its own PR**.
  - **Merge rule (self-merge, unenforced, so stated firmly)**: merge only when (a) `gh pr checks` is all green **and** (b) the branch is up to date with `main`. If `main` moved, rebase, push, and wait for CI again, because two PRs that each passed alone can still break `main` together. Merge with `gh pr merge --squash --delete-branch`. Never merge a red or pending PR, never push directly to `main`, never force-push `main`.
  - **If `main` goes red**: fixing it beats any other work. The author of the breaking merge reverts it (`git revert` via a PR, or a fix PR if it's trivial). Anyone else who notices comments on the merged PR.
  - **Collisions**: don't take an assigned issue. Don't edit files outside your issue's scope without saying so in the PR. Put new features in their own scene/script rather than growing `main.tscn`/`game.gd`. Always commit `.uid` files alongside their resource.
  - **Godot conventions** in use: tabs, typed GDScript, `##` doc comments at the top of each script, host-authoritative game state, and UI built in code or in small scenes.
  - Rebase on `main` before marking ready; resolve `.tscn` conflicts by re-opening the scene in Godot rather than hand-merging when in doubt.
- **`CONTRIBUTING.md`**: the human version of the above. It covers prerequisites (Git, `gh`), setup, the claim → branch → PR → review → **squash merge** flow, how to run multiplayer locally, and where design lives (`docs/DESIGN.md`).
- **README**: replace the hard-coded `D:\` path with relative instructions, point to `tools/setup.sh` and `CONTRIBUTING.md`, and add a CI badge.

### 8. GitHub configuration

In-repo files, committed with the rest:
- `.github/ISSUE_TEMPLATE/task.yml`: Goal, Done-when, Files/area likely touched, Milestone.
- `.github/ISSUE_TEMPLATE/bug.yml`: Steps, Expected, Actual, Logs.
- `.github/pull_request_template.md`: `Closes #`, What changed, How verified (with a `tools/check.sh` checkbox), and Screenshots if visual.

Changes on github.com (outward-facing; each confirmed with the user before running, and run with `gh`):
- Labels: `area:network`, `area:gameplay`, `area:ui`, `area:level`, `area:tooling`, `bug`, `good first task`.
- Milestones `M2 Core heist` … `M6 Steam + Demo`, matching `docs/DESIGN.md`.
- **Seed M2 issues** split for parallel work, each scoped to its own files: player interaction system, loot bags, guard patrol + vision cone, alarm system, escape van + timer, win/lose flow, and a hand-made vault level scene.
- **No branch protection** (not available for private repos on Free). If the owner upgrades or makes the repo public later, turn on "require PR + passing `ci` check + up to date with `main`", with no required approvals. `CONTRIBUTING.md` notes this as a one-line follow-up.

**Order of landing** (builder's call, recorded here): the hotspot split (§6) is a pure refactor of `main.tscn`/`game.gd`, so it lands as **its own first PR**, followed by tooling/CI/docs. GitHub-side changes (labels, milestones, issues) come last, after CI is on `main`, so the seed issues can reference the finished workflow. Each GitHub-side change is shown to the user and confirmed before it runs.

### 9. Repo hygiene

- `.gitignore`: add `.godot-bin`, `.claude/settings.local.json`, and the smoke-test temp dir if it's inside the repo.
- `.gitattributes`: unchanged (already LF-normalises text and marks binaries); add `*.uid text` explicitly for clarity.

## Decided by the user

- Contributors are on **separate machines**.
- **GitHub-native** approach (B).
- Repo stays **private on GitHub Free**, so the CI gate is a written rule backed by CI on `main`, not enforced protection.
- **Claude self-merges** its own PR once CI is green and the branch is up to date with `main`. No human review is required.
- Contributors are **write-access collaborators**, not forks.

## Calls made in this design (open to correction)

- Bash-only tooling (Git Bash on Windows).
- Godot installs per-user outside the repo, located via `$GODOT` / `.godot-bin` / PATH.
- GUT vendored into `addons/gut/`.
- Smoke test passes on log assertions plus a new `--quit-after` flag.
- Linux-only CI.
- The level/HUD/pause split is part of this work.
- Squash-merge, `NN-slug` branch names, and claiming by assignment.
- "Main is red" policy: the breaking author reverts first.
- Hotspot split lands as its own first PR; GitHub-side setup happens last.
- Seed M2 issues are proposed, not final. The user can edit the list before creation.

## Left to the builder

- Exact GUT version and its CLI invocation for 4.7.
- Exact timeouts in the smoke test, tuned so it passes reliably on `ubuntu-latest`.
- How `game.gd` wires to the HUD/pause scenes (signals vs direct calls), as long as behaviour is unchanged.
- Wording of docs and templates, kept short.
