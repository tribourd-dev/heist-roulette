# Launch checklist and release-candidate process

How a build goes from `main` to players: the demo (#89), Steam Playtest builds, and 1.0. Hotfixes after launch follow `docs/release/hotfix.md` (#101). Run this top to bottom for every release; copy the checklist into the release's tracking issue and tick it there.

## 1. Roles and sign-off

Each release names a person for each role in its tracking issue. One person can hold several roles, but **the release owner can't sign off QA on their own build**.

| Role | Signs off | Default |
|---|---|---|
| **Release owner** | Runs this checklist, makes the go/no-go call, presses the button | Repo owner |
| **QA** | The regression checklist (`docs/qa/test-plan.md` §4) on the RC, and the Steam Deck pass | Whoever didn't build it |
| **Network** | A 4-player online session on Steam from two homes (`docs/qa`, #129) | Online/voice owner |
| **Store** | Store page, capsules, trailer, prices, release date (#87, #88) | Production |
| **Privacy** | Privacy notice and `docs/privacy.md` match what the build sends (#91) | Release owner |

## 2. Versions

- `project.godot` → `application/config/version` uses `MAJOR.MINOR.PATCH` (e.g. `1.0.0`). Sentry tags releases with it (`heist-roulette@1.0.0`), so set it **before** building.
- **`Network.PROTOCOL_VERSION`** goes up by one whenever anything sent over the network changes (RPC signatures, synced properties, lobby data). Players on different protocol versions can't join each other, so a protocol bump means every player has to update.
- Profile saves are migrated by `Profile.migrate()`. A release that changes the save format adds a migration and a test, and never drops old fields without one.

## 3. Branches and tags

```
main ──●──●──●──●──●──●──▶
            \
             release/1.0 ──●(rc1)──●(rc2)──●(v1.0.0)
```

1. **Feature freeze**: create `release/X.Y` from `main` (`git switch -c release/X.Y origin/main && git push -u origin release/X.Y`). Announce it in the tracking issue.
2. **Release candidates**: tag the branch `vX.Y.Z-rcN` (annotated: `git tag -a v1.0.0-rc1 -m "RC1"`) and build from the tag.
3. **Only fixes** go into `release/X.Y`, and every fix lands in `main` **first**: merge the fix PR to `main` as usual, then cherry-pick it onto the release branch through a PR (`git cherry-pick -x <sha>`). Nothing goes to the release branch only.
4. **Final**: when an RC passes everything below with no changes, tag the same commit `vX.Y.Z` and ship that tag.
5. `main` keeps moving during the freeze; it never merges the release branch back (the fixes are already there).

The same branch rules as `main` apply: PRs only, CI green, never force-push.

## 4. Release-candidate checklist

### Build

- [ ] Version set in `project.godot`; `PROTOCOL_VERSION` bumped if the network changed.
- [ ] `tools/check.sh` prints `CHECK PASSED` on the tag; CI green.
- [ ] Exported with the CI export job (#89) for **Windows x86_64** and **Linux x86_64**, from the tag, with release export templates (not debug).
- [ ] The build carries the Sentry DSN (from the `SENTRY_DSN` secret) and its native symbols are uploaded (#155). Run `gh workflow run sentry-check.yml` on the tag: it must pass.
- [ ] The export log shows `windows_release_x86_64.exe: OK` (the Windows template with debug symbols, not the official one) and the "Upload debug symbols to Sentry" step uploaded files. Run the Windows build with `-- --telemetry --native-crash-test`: Sentry gets a minidump whose engine frames have file and line (#155). After a Godot upgrade, first run `gh workflow run godot-templates.yml`.
- [ ] Demo builds only: only the demo's targets are reachable (#89).

### Play (QA)

- [ ] Regression checklist in `docs/qa/test-plan.md` §4 on Windows, as host and as client.
- [ ] One full heist on each target, with a saboteur, ending in each outcome at least once across the session (crew wins, saboteur wins, busted).
- [ ] Steam Deck: the performance budget (#97) holds in the busiest view of each target; every action works on the controller; text readable at 100 % interface size.
- [ ] First launch on a clean machine: the privacy notice shows once; the tutorial prompt shows once; settings save and reload.
- [ ] A save from the previous release loads and keeps rank, cash and unlocks.
- [ ] Every language (#96) shows no missing or overflowing text on the main menu, HUD, role card, results and settings.
- [ ] No P0 or P1 bugs open against the release (`gh issue list --label bug --search "P0 OR P1"`).
- [ ] The hotfix process (`docs/release/hotfix.md`) has been rehearsed once on an RC, including a rollback.

### Online (Network)

- [ ] 4 players on Steam from at least two homes: lobby invite, join from the overlay, a full heist, a mid-heist joiner spectating, the host leaving (everyone sees "The host ended the game.").
- [ ] Proximity voice heard at the right distances, muted through walls; nobody hears spectators.
- [ ] A client on the previous protocol version gets the clear "different version" message.

### Store (Store)

- [ ] Store page text, tags, system requirements (from the Steam Deck pass) and screenshots match this build.
- [ ] Capsule images, trailer and price are final and approved in Steamworks (#87, #88).
- [ ] Achievements (#90) are published in Steamworks, and each one has been unlocked once on this build.
- [ ] Release date and time (and time zone) agreed; Steam's review of the build and store page has passed (it can take several days: submit early).

### Privacy and legal

- [ ] `docs/privacy.md` matches what Telemetry sends; the privacy note is linked from the store page.
- [ ] `docs/audio-credits.md` and every third-party licence (GodotSteam, Sentry SDK, GUT is dev-only, asset packs) are listed in the in-game credits / `LICENSES`.
- [ ] The EU default for crash reports has been confirmed (crash spec, open question 1).

## 5. Uploading to Steam (SteamPipe)

Done by the release owner, with Steamworks access. The real App ID replaces Valve's test app 480 (`SteamService.APP_ID`) before the first Playtest or demo build.

1. Put the exported builds in `build/windows/` and `build/linux/`.
2. Use the `app_build_<appid>.vdf` / `depot_build_<depotid>.vdf` scripts in `tools/steam/` (added with #89): one depot per platform.
3. Upload with `steamcmd +login <builder account> +run_app_build tools/steam/app_build_<appid>.vdf +quit`. The builder account is a dedicated Steamworks account with only build permissions; its login is never committed or shared in chat.
4. In Steamworks → SteamPipe → Builds: set the new build live on the **`beta`** branch first, install it from Steam on two machines (one Windows, one Steam Deck), play one heist.
5. When it's good, set the same build live on **`default`** at the release time.

## 6. Go / no-go

At the agreed time, the release owner checks:

- [ ] Every box above is ticked by the person in its role.
- [ ] No new P0/P1 since the last RC.
- [ ] Someone is available for the next 24 hours to watch Sentry and the Steam forums, and to run a hotfix (`docs/release/hotfix.md`).

**Go**: set the build live on `default`, publish the store page (or flip the release), post the announcement, tag `vX.Y.Z`. **No-go**: write down why in the tracking issue, fix on `main`, cherry-pick, cut the next RC.

## 7. After release

- Watch Sentry for new issues grouped under the new release for the first 48 hours; anything P0 gets a hotfix.
- Compare heist stats (with the consent of those who opted in) against the previous release's for saboteur win rate.
- Close the release's tracking issue with links to the tag, the Steam build id and the Sentry release.
