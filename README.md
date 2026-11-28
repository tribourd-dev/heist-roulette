# Heist Roulette

Co-op heist game with secret objectives and a possible saboteur. Built with **Godot 4.7**.

See [docs/DESIGN.md](docs/DESIGN.md) for the full design.

## Open the project

1. Launch Godot (Start menu → "Godot", or run `godot` in a new terminal).
2. **Import** → choose `D:\heist-roulette\project.godot`.
3. Press **F5** to run.

## Test multiplayer locally

In the editor: **Debug → Customize Run Instances…** → enable multiple instances → set to 2. Press F5, click **Host** in one window and **Join** in the other.

## Controls

Click into the window, then:

| Key | Action |
|-----|--------|
| WASD / arrows | Move |
| Mouse | Look |
| Shift | Sprint (not while carrying loot) |
| Space | Jump (not while carrying loot) |
| **E (hold)** | Use: crack vault, disable cameras, grab loot, free a caught teammate, leave in the van |
| **G** | Drop the loot you're carrying |
| Esc | Pause (Resume / Leave game) |

## The bank job (M2)

Sneak in the back door, find the **security panel** in the office (west) to kill the cameras, crack the **vault** (north-east, 6 s hold), and carry loot bags out to the **green zone** behind the van. Hold E on the van's back door to leave — everyone standing in the green zone escapes.

Guards build suspicion (**?**) when they see you; full suspicion or a camera spotting you sets off the **alarm**: guards chase and catch anyone they reach, and the police arrive in 90 s. Carrying loot makes you slower than a chasing guard — drop it (G) to outrun them. Caught teammates can be freed by holding E on them.

## Dev flags

Add after `--` on the command line, or in each run instance's arguments:

| Flag | Effect |
|------|--------|
| `--host` | Host immediately |
| `--join[=IP]` | Join immediately (default `127.0.0.1`) |
| `--port=N` | Use port N instead of 7777 |
| `--bot` | Your player walks forward in a circle by itself |
| `--log` | Print every player's position and the heist state once a second |
| `--start-at=X,Z` | Spawn your player at X,Z (e.g. `0,-2` = in the hall) |
| `--shot=PATH` | Save a PNG screenshot after 4 s |
| `--dev-heist-run` | (host) Teleport through a scripted successful heist and print the results |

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
