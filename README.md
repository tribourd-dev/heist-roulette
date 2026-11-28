# Heist Roulette

Co-op heist game with secret objectives and a possible saboteur. Built with **Godot 4.7**.

See [docs/DESIGN.md](docs/DESIGN.md) for the full design.

## Open the project

1. Launch Godot (Start menu → "Godot", or run `godot` in a new terminal).
2. **Import** → choose `D:\heist-roulette\project.godot`.
3. Press **F5** to run.

## Test multiplayer locally

In the editor: **Debug → Customize Run Instances…** → enable multiple instances → set to 2. Press F5, click **Host** in one window and **Join** in the other.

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
