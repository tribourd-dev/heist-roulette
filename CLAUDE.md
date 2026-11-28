# CLAUDE.md

Heist Roulette is a first-person co-op heist game in **Godot 4.7.2 / GDScript**. Several people work on it in parallel, each with their own Claude on their own machine. GitHub is the only shared space. Design: `docs/DESIGN.md`.

## Commands (bash; on Windows use Git Bash)

| Command | What it does |
|---|---|
| `tools/setup.sh` | First-time setup: installs Godot 4.7.2 outside the repo, writes `.godot-bin`, imports the project. Safe to re-run. |
| `tools/test.sh` | GUT unit tests (`tests/unit/`), headless. |
| `tools/smoke_test.sh` | Headless host + bot client; checks they connect and sync. Logs go to `.smoke/`. |
| `tools/check.sh` | Unit tests + smoke test. **Must print `CHECK PASSED` before every PR.** CI runs the same thing. |

- Godot binary: `source tools/lib.sh; godot_bin` (or set `GODOT=/path/to/godot`).
- **Never** use `godot --check-only` to verify scripts. It skips autoloads and falsely reports `Identifier not found: Network`. Use `tools/check.sh` or a headless run.

Dev flags go after `--`, e.g. `"$(godot_bin)" --headless --path . -- --host --log --quit-after=10`:

| Flag | Effect |
|---|---|
| `--host` | Host immediately |
| `--join[=IP]` | Join immediately (default `127.0.0.1`) |
| `--bot` | Your player walks in a circle by itself |
| `--log` | Print every player's position once a second |
| `--shot=PATH` | Save a screenshot after ~4 s (needs a window, not `--headless`) |
| `--quit-after=SECONDS` | Leave and quit cleanly after that long |

## Workflow

1. Pick an **unassigned** issue (`gh issue list --search "no:assignee"`). Claim it: `gh issue edit N --add-assignee @me`, plus a one-line comment on your plan.
2. Branch from fresh `main`: `git switch main && git pull && git switch -c N-short-slug`.
3. Small, focused commits. Add or extend GUT tests for logic you add.
4. `tools/check.sh` → `CHECK PASSED`. Push, then `gh pr create` with `Closes #N` in the body (the PR template has the sections).
5. **Merge it yourself**, but only when **both** hold:
   - `gh pr checks` is all green, **and**
   - the branch is up to date with `main`. If `main` moved, `git pull --rebase origin main`, re-run `tools/check.sh`, then `git push --force-with-lease` (your own branch only; a rebased branch needs it) and wait for CI again. Two PRs that pass separately can still break `main` together.

   Then: `gh pr merge --squash --delete-branch`.

Branch protection can't be enforced on this private repo, so these rules are on you:
- Never merge a red or pending PR.
- Never push to `main` directly, never force-push `main`.
- **If `main` goes red, fixing it comes before any other work.** The author of the breaking merge reverts it via a PR (`git revert <sha>`). If you notice it and it's not yours, comment on the merged PR.

## Avoiding collisions

- Don't work on an issue assigned to someone else. If you need to, comment and ask.
- Stay inside your issue's scope. If you must touch files outside it, say so in the PR description.
- Put new features in **their own scene/script**. Don't grow `scenes/main.tscn` or `scripts/gameplay/game.gd`; instance or hook into them minimally.
- Always commit `.uid` files together with the resource they belong to.
- `.tscn` merge conflicts: prefer redoing your change in the editor on top of `main` over hand-merging the text.

## Conventions

- Tabs. Typed GDScript (`var x: int`, `-> void`). `##` doc comment at the top of every script saying what it is for.
- Game state (loot, alarms, objectives) is **host-authoritative**. Each player's own movement is owned by that player's peer (see `player.gd`).
- UI is built in code inside small scenes (see `scripts/ui/*.gd`).
- Networking goes through the `Network` autoload. Gameplay code doesn't touch transport details.

## Layout

```
scenes/main.tscn      root scene (instances level + UI)
scenes/levels/        level scenes (test_room.tscn)
scenes/ui/            HUD, pause menu
scripts/autoload/     Network singleton
scripts/gameplay/     game.gd (session/spawn), player.gd
scripts/ui/           menu, HUD, pause menu
tests/unit/           GUT tests (test_*.gd, extends GutTest)
tools/                setup/test/smoke/check scripts
addons/gut/           GUT 9.7.1 (vendored, don't edit)
```
