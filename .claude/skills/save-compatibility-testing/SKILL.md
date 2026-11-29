---
name: save-compatibility-testing
description: "Use when changing anything stored in the Heist Roulette profile save (`Profile.data`, `profile.gd`) or settings. Trigger on: save, profile, unlocks, settings storage, migration, version bump."
---

# Save compatibility testing

- The save is versioned JSON (`user://profile.json`, or `profile_NAME.json` with `--profile=NAME`) with corrupt-file recovery.
- Every schema change: bump the version, add a migration from the previous one, and a test that loads an old save and checks nothing is lost.
- Unknown keys survive a load and save (collaborators on newer branches).
- A missing, empty or truncated file, or a wrong type for a known key, loads defaults without a crash and keeps a backup of the bad file.
- Settings (`settings.gd`) follow the same rules.
