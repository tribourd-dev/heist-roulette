# Heist Roulette

![ci](https://github.com/tribourd-dev/heist-roulette/actions/workflows/ci.yml/badge.svg)

Co-op heist game with secret objectives and a possible saboteur. Built with **Godot 4.7**.

See [docs/DESIGN.md](docs/DESIGN.md) for the full design, and [CONTRIBUTING.md](CONTRIBUTING.md) to start working on it.

## Getting started

Needs Git (Git Bash on Windows) and, for contributing, the GitHub CLI.

```bash
git clone https://github.com/tribourd-dev/heist-roulette.git
cd heist-roulette
tools/setup.sh     # installs Godot 4.7.2 for your OS and imports the project
tools/check.sh     # unit tests + multiplayer smoke test → CHECK PASSED
```

Open the editor with `"$(cat .godot-bin)" --path . -e` and press **F5** to run.

## Test multiplayer locally

In the editor: **Debug → Customize Run Instances…** → enable multiple instances → set to 2. Press F5, click **Host** in one window and **Join** in the other. Click into the window, then: **WASD** move · **mouse** look · **Shift** sprint · **Space** jump · **Esc** pause (Resume / Leave game).

Dev flags (add after `--` on the command line, or in each run instance's arguments):

| Flag | Effect |
|------|--------|
| `--host` | Host immediately |
| `--join[=IP]` | Join immediately (default `127.0.0.1`) |
| `--bot` | Your player walks in a circle by itself |
| `--log` | Print every player's position once a second |
| `--shot=PATH` | Save a screenshot after ~4 seconds |
| `--quit-after=SECONDS` | Leave the game and quit after that long |

## Layout

```
scenes/          .tscn scenes (main.tscn, levels/, ui/)
scripts/
  autoload/      global singletons (Network)
  ui/            menus & HUD
  gameplay/      players, guards, loot, objectives
assets/          models, textures, audio, fonts
addons/          third-party plugins (GUT; GodotSteam later)
tests/unit/      GUT unit tests
tools/           setup, test, smoke-test and check scripts
docs/            design docs
```
