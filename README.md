# Heist Roulette

Co-op heist game with secret objectives and a possible saboteur. Built with **Godot 4.7**.

See [docs/DESIGN.md](docs/DESIGN.md) for the full design.

## Open the project

1. Launch Godot (Start menu → "Godot", or run `godot` in a new terminal).
2. **Import** → choose `D:\heist-roulette\project.godot`.
3. Press **F5** to run.

## Test multiplayer locally

In the editor: **Debug → Customize Run Instances…** → enable multiple instances → set to 2. Press F5, click **Host** in one window and **Join** in the other. Click into the window, then: **WASD** move · **mouse** look · **Shift** sprint · **Space** jump · **Esc** pause (Resume / Leave game).

Dev flags (add after `--` on the command line, or in each run instance's arguments):

| Flag | Effect |
|------|--------|
| `--host` | Host immediately |
| `--join[=IP]` | Join immediately (default `127.0.0.1`) |
| `--bot` | Your player walks in a circle by itself |
| `--log` | Print every player's position once a second |

## Layout

```
scenes/          .tscn scenes
scripts/
  autoload/      global singletons (Network)
  ui/            menus & HUD
  gameplay/      players, guards, loot, objectives
assets/          models, textures, audio, fonts
addons/          third-party plugins (GodotSteam, GUT)
tests/           GUT unit tests
docs/            design docs
```
