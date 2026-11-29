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
| **Q** | Throw the loot you're carrying where you're looking (it lands as a dropped bag; landing in the green zone doesn't secure it) |
| **T (hold)** | Take the loot a teammate is carrying (look at them; 1 s). Hand-off or theft: only you know |
| Tab | Show/hide your secret corner: your objective, or the saboteur's tasks |
| Esc | Pause (Resume / Leave game) |

## The bank job (M2)

Everyone starts **staging at the van**: guards are idle until the host holds E on the van to **start the heist** (Play again brings everyone back to the van). Then sneak in the back door, find the **security panel** in the office (west) to kill the cameras, crack the **vault** (north-east, 6 s hold), and carry loot bags out to the **green zone** behind the van. Hold E on the van's back door to leave — everyone standing in the green zone escapes.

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
| `--dev-heist-run` | (host) Teleport through a scripted successful heist and print the results (implies `--start-heist`) |
| `--start-heist` | (host) Skip staging: start the heist as soon as you're hosting |
| `--dev-restraint-run` | (host) Once 2 clients join, grab → tie → untie → struggle on them and print each step |
| `--saboteur=PEER\|none` | (host) Force who the saboteur is, e.g. `1` = the host, `none` = no saboteur |
| `--net-delay=MS` | Pretend every received movement update arrives MS ms late, to try the interpolation under lag |
| `--quit-after=SECONDS` | Leave the game and quit after that long (clean exit for scripts/CI) |

## Layout

```
scenes/          .tscn scenes (main.tscn, levels/, ui/)
scripts/
  autoload/      global singletons (Network)
  ui/            menus, HUD, results screen
  gameplay/      players, guards, cameras, loot, heist rules
assets/          models, textures, audio, fonts
addons/          third-party plugins (GUT; GodotSteam later)
tests/unit/      GUT unit tests
tools/           setup, test, smoke-test and check scripts
docs/            design docs
```
