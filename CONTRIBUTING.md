# Contributing to Heist Roulette

Several of us work on this at once, usually each with our own Claude Code instance. Everything here is designed so that works without stepping on each other. If you're using Claude, it reads [`CLAUDE.md`](CLAUDE.md) automatically. This file is the human version.

## Prerequisites

- **Git**. On Windows install [Git for Windows](https://git-scm.com/download/win); all `tools/` scripts run in **Git Bash**.
- **GitHub CLI**: [cli.github.com](https://cli.github.com), then `gh auth login`.
- **Git LFS**: [git-lfs.com](https://git-lfs.com) (Git for Windows includes it). Game assets under `assets/` are LFS files; `tools/setup.sh` installs the hooks and pulls them.
- Write access to `tribourd-dev/heist-roulette` (ask the owner to add you as a collaborator).

## Setup

```bash
git clone https://github.com/tribourd-dev/heist-roulette.git
cd heist-roulette
tools/setup.sh      # installs Godot 4.7.2 for your OS, imports the project
tools/check.sh      # should end with CHECK PASSED
```

`setup.sh` installs Godot outside the repo and records the path in `.godot-bin` (gitignored). To use a Godot 4.7.2 you already have, run `GODOT=/path/to/godot tools/setup.sh`.

Open the editor with `"$(cat .godot-bin)" --path . -e`. On Windows use the non-`_console` exe next to it for a normal window.

## Playing multiplayer locally

In the editor: **Debug → Customize Run Instances…** → enable multiple instances → 2. Press F5, click **Host** in one window and **Join** in the other. Controls: WASD move, mouse look, Shift sprint, Space jump, Esc pause.

Dev flags (`--host`, `--join`, `--bot`, `--log`, `--shot=PATH`, `--quit-after=SECONDS`) are listed in [`CLAUDE.md`](CLAUDE.md#commands-bash-on-windows-use-git-bash).

## How work flows

1. **Find a task**: open issues in the current milestone. Unassigned means free.
2. **Claim it**: assign yourself (`gh issue edit N --add-assignee @me`) and leave a short comment.
3. **Branch** from up-to-date `main`: `N-short-slug`.
4. **Verify**: `tools/check.sh` must pass.
5. **Open a PR** with `Closes #N`. CI runs the same checks.
6. **Merge** (squash) once CI is green **and** your branch is up to date with `main`. If `main` moved since CI ran, `git pull --rebase origin main`, re-run `tools/check.sh`, `git push --force-with-lease` (your own branch only), and let CI run again. Use `gh pr merge --squash --delete-branch`.

There are no required reviews. Ask for one if you want a second opinion.

### Rules we rely on (not enforced by GitHub)

Branch protection isn't available for private repos on GitHub Free, so:
- Don't merge red or pending PRs. Don't push or force-push to `main`.
- If `main` goes red, fixing it comes first. Whoever merged the breaking change reverts it.
- If the repo ever moves to a paid plan or goes public, turn on branch protection for `main`: require a PR, require the `ci / check` status, and require branches to be up to date.

### Staying out of each other's way

- One issue, one branch, one PR. Keep PRs small.
- New features get their own scenes and scripts. Avoid editing `scenes/main.tscn` and `scripts/gameplay/game.gd` beyond minimal hooks.
- Commit `.uid` files with their resources.
- For `.tscn` conflicts, redo your change in the editor on top of `main` instead of hand-merging.

## Tests

- Unit tests live in `tests/unit/test_*.gd` and extend `GutTest` ([GUT docs](https://gut.readthedocs.io)). Run them with `tools/test.sh`.
- `tools/smoke_test.sh` checks that a headless host and client connect and sync. If it fails, read `.smoke/host.log` and `.smoke/client.log`. In CI they're uploaded as the `smoke-logs` artifact (`gh run download <run-id> -n smoke-logs`).

## Filing issues

Use the **Task** or **Bug** template. A good task says what "done" looks like and which files or area it'll touch, so others can tell whether it overlaps their work.
