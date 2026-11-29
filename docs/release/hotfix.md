# Hotfix / day-1 patch process

How to ship a fix within hours of a release without breaking `main` or the players' saves. The full release process is `launch-checklist.md`; this is the short path for one urgent fix.

## When it's a hotfix

A hotfix is for something that **can't wait for the next release**: a crash many players hit (Sentry shows it climbing), a soft-lock, a desync that ruins heists, a broken store/achievement integration, or a security problem. Everything else waits for the next regular release.

One problem per hotfix. Don't bundle "while we're at it" changes: each extra change is risk you can't test properly in a few hours.

## The rules

- **Fix on `main` first**, through a normal PR (tests, `tools/check.sh`, green CI). Then bring the same commit to the hotfix branch. `main` never misses a fix that players have.
- **Never change the save format** in a hotfix (`Profile.migrate()` stays as it is), so rolling back is always safe.
- **Don't bump `Network.PROTOCOL_VERSION`** unless the bug is in the protocol itself. A protocol bump forces every player to update before they can play together again.
- Patch version only: `1.0.0` → `1.0.1`.

## Steps

Times are rough targets for a day-1 patch.

| # | Step | Who | ~Time |
|---|---|---|---|
| 1 | Open a `P0:` issue: what breaks, how many players (Sentry), how to reproduce. Name a hotfix owner. | Whoever spots it | 10 min |
| 2 | Fix it on `main`: branch, failing test first, fix, `tools/check.sh`, PR, green CI, merge. | Hotfix owner | 1–2 h |
| 3 | Branch from the **released tag**, not from `main`: `git switch -c hotfix/1.0.1 v1.0.0` | Hotfix owner | 1 min |
| 4 | Bring the fix over: `git cherry-pick -x <sha from main>`; set `config/version="1.0.1"` in `project.godot`; push; open a PR **into `hotfix/1.0.1`**; CI must be green. | Hotfix owner | 15 min |
| 5 | Tag the hotfix branch: `git tag -a v1.0.1 -m "Hotfix: <what>" && git push origin v1.0.1`. The **export** workflow builds all four presets with the DSN and version baked in. | Release owner | 15 min (CI) |
| 6 | QA the build from the workflow artifact: the bug's repro, then the short smoke list below. | QA | 30 min |
| 7 | Upload with SteamPipe and set it live on the **`beta`** branch; install from Steam on one Windows PC and one Steam Deck; play one heist. | Release owner | 30 min |
| 8 | Set the build live on **`default`**. Post patch notes (what was fixed, nothing else). | Release owner | 10 min |
| 9 | Watch Sentry for the next 24 h: the crash group should stop for `heist-roulette@1.0.1`. Close the `P0:` issue with links to the tag and the Steam build id. | Hotfix owner | — |

The hotfix branch is deleted once the next regular release ships from `main` (which already has the fix).

### Smoke list (step 6)

- Starts from Steam; privacy notice and saves behave; settings load.
- Host a Steam lobby, a friend joins, one full heist on the bank to the results screen.
- The demo build (if it's affected) is still bank-only with the wishlist button.

## Rolling back

If the hotfix makes things worse:

1. In Steamworks → SteamPipe → Builds, set the **previous build** live on `default` again. It takes effect for players at once; this is why every release and hotfix keeps its build id in its issue.
2. Saves are safe: hotfixes never change the save format.
3. If the hotfix bumped `PROTOCOL_VERSION` (avoid this), players who already updated can't play with players who rolled back until everyone restarts Steam. Say so in the announcement.
4. Revert the change on `main` with a PR (`git revert <sha>`), and open a new `P0:` issue for a better fix.

## Rehearsal (before launch)

Do the whole thing once on a release candidate, so day 1 isn't the first time:

- [ ] From the current RC tag, make `hotfix/<version>` with a harmless change (e.g. a version string), tag it `v<version>-rc-hotfix`, and let the export workflow build it.
- [ ] Upload it to a private Steam branch, install it on two machines, then roll back to the RC build.
- [ ] Write down how long each step took in the release tracking issue, and fix anything that was slower than the table above.

This rehearsal is a box in `launch-checklist.md` §4.
