# Decisions

> Short decision records: what we chose, why, and what would change our mind. Newest first. The full reasoning is in the linked spec or PR.

| Date | Decision | Why | Revisit if |
|---|---|---|---|
| 2026-11-30 | **Music and the missing SFX are generated locally with Stable Audio 3, not a licensed stem pack** (#71, #72). Casing and alarm layers are frequency bands of one loop (bass, then mids, then highs) rather than separately composed stems. | The owner set up the ComfyUI audio workflow, approved the style from a first batch and accepted the Stability AI Community License (register before release). Separately generated stems wouldn't share a groove, key or form, so they can't be stacked; bands of one 16-bar loop always line up, and adding the upper bands brings in the melody. | Revenue passes USD 1M (the licence ends), playtests find the intensity changes too subtle, or a composer delivers real stems |
| 2026-11-30 | **An odd layout seed picks what its even neighbour picks** (`Level.choice` keys on seed / 2; seeds 0 and 1 are the original layout). | Every odd seed is then exactly a mirrored twin, and `test_variants`' mirror check no longer searches for an odd seed whose picks match, which grew with every option (the museum alone adds five). Seed 0 is unchanged. | A map wants mirrored and unmirrored layouts to differ in more than the mirror |
| 2026-11-30 | **The museum's loading bay is a normal way in, not "start inside a delivery crate".** | Spawning is shared code (`game.gd`, the van); a per-approach spawn would touch every target and the session rules for one idea. The ramp, the chained roller door and the basement give the same quiet delivery route. | Approaches get a spawn point of their own |
| 2026-11-30 | **Ground holes mirror with the target** (the layout seed is read before the street is built). | A basement ramp on one side of the street must move with a mirrored layout; the street itself is symmetric, so nothing else changes. | — |
| 2026-11-29 | **No Godot MCP committed to the repo.** `godot-mcp-runtime` is recommended per person. | It temporarily edits `project.godot` and runs arbitrary GDScript. That's fine locally, but it must never ship or be committed. | A Phase 2 evaluation picks another server |
| 2026-11-29 | **Vendor 9 skills; reject full frameworks** (#214). | Donchitos's settings and hooks would override our workflow, and some skills run shell helpers on load. superpowers already covers the process skills. | A rejected repo adds Godot content we need |
| 2026-11-29 | **Crouch is a toggle (C / R3); the owner reports their gait** (#215). | Toggle is standard for stealth. Gait from the owner's own velocity avoids lag making a walk sound like a sprint (independent review). | Playtests ask for hold-to-crouch (add a setting) |
| 2026-11-29 | **Footsteps: walk 3 m, sprint 9 m, walls muffle, only masked players.** | A 4 m walk radius made brushing past a guard almost an automatic alarm (review finding). | Human playtests say stealth is too easy |
| 2026-11-29 | **"Cash delivery" surprise became "power flicker"** (#212). | A hidden extra loot bag on every level would shift loot counts and the most-valuable-bag objective. | Loot gets data-driven definitions |
| 2026-11-29 | **No staff disguises.** | The keycard cloner and casing cover it; it needs uniform art to read. | Art for uniforms exists |
| 2026-11-29 | **Weapons are non-lethal** (pistol for hold-ups and warning shots, a taser). | Comedic caper tone; fictional abstraction. | Never, for 1.0 |
| 2026-11-29 | **Real heists start unmasked (casing).** | The first beat of a heist; a cost to scouting. | Repeat players find it slow (a host skip option) |
| 2026-11-29 | **Radio check-ins removed** (#196). | The owner asked; it was busywork. | — |
| earlier | **Host-authoritative rules; each peer owns its movement.** | Saboteur integrity plus responsive movement. | — |
| earlier | **GUT is the unit-test framework.** | Already in use for about 700 tests. gdUnit4 would duplicate it. | GUT stops supporting our Godot version |
| earlier | **Levels are built in code.** | Fast iteration in greybox, deterministic for every peer, mirrored and varied by seed. | Art kits arrive: then scene-authored dressing on top of code-built gameplay geometry |
| earlier | **Crash reports on by default, stats opt-in** (`docs/privacy.md`). | Stability needs crash data; no personal data is sent. | Store or legal guidance says otherwise |
