# Takedowns, pay phones and guard radios — design

> Date: 2026-11-29 · Status: approved. The owner asked for this direction ("it should really feel like a real-life robbery") and delegated the details; anything marked **[call]** can be overruled in review. · Builds on the levels + hostages spec (civilians, hostages, drag) and the content-complete spec.

## Intent

A real robbery is about **controlling people**: who sees you, who can call for help, and what happens when someone goes missing. Today guards can only be avoided, and a witness can only run to a guard. This spec makes every person in a target a decision:

- **take them out quietly**, which costs time and needs a hiding place;
- **take them out by force**, which is fast but loud;
- **or leave them**, and watch them.

Witnesses who've seen too much go for the **pay phone**. Missing guards are noticed by **dispatch**. The crew that plans for both gets in and out unseen; the crew that doesn't hears sirens early.

## Goals

- **Takedowns** of guards and civilians: silent (from behind, unseen) or brute force (any angle, loud). The target is **out cold** for a while, then wakes. **Tie** them to keep them out.
- **Bodies matter**: a guard who sees someone down or tied raises suspicion; a civilian who sees it panics. Bodies can be **dragged** out of sight.
- **Pay phones**: panicked civilians call the police from a phone. The crew can **cut the line** beforehand, quietly with bolt cutters or loudly by hand.
- **Guard radios**: dispatch checks in on every guard. A guard who's out can't answer, and the crew has a short window to answer for him, or the alarm goes.
- New sabotage tasks and objectives that use all of this.

## Non-goals

- Killing, blood or weapons. Takedowns are chokeholds and shoves; everyone wakes up. The tone stays heist comedy, as in the levels spec.
- Guard combat during the alarm. Alarmed guards can't be taken down; they chase.
- New art. The looks are greybox: a person lying down, a "Zzz", a ringing phone.

## Anti-goals

- **Takedowns as the best answer every time.** Each one creates a body to hide, a radio to answer, or a witness, so sneaking past stays a real choice.
- **Instant, unfair alarms.** Every new failure has a window the crew can see and act on: the wake-up timer, the phone call, the radio squawk.
- **Hidden-information leaks.** Who took someone down, and whether they answered a radio, is visible in the world. Roles are never revealed by these systems.

## Approaches

| | Approach | Trade-offs |
|---|---|---|
| **A** | **One `Takedowns` provider** for knocking out guards and civilians, with an "out cold" state on both NPC kinds. Hostages (tie, drag) and Civilian (run to report) are extended to cover guards and phones. `PayPhone` is an `Obstacle`. Radios live in `Guard`. | Reuses the hold-action protocol, the drag code and the obstacle framework. A few files grow, but each change is small and testable. |
| B | A generic "NPC body" component shared by guards and civilians, refactored first. | Cleaner in the long run, but a big refactor of two working, tested scripts before anything new ships. |

**Picked: A [call].** Small steps that each keep everything green. B is worth doing when a third NPC kind appears.

## Rules

### Takedowns

| | Silent | Brute force |
|---|---|---|
| Who | A guard (not alerted) or a civilian | A guard (not alerted) or a civilian |
| Where from | **Behind**: you're outside their view cone, and they aren't suspicious of you (guard suspicion < 0.5, civilian not witnessing) | Anywhere |
| Range | 1.5 m | 1.8 m |
| Hands | Empty (no tool, no loot, not dragging) | Empty |
| Time | Hold E, **1.5 s** | Hold E, **0.5 s** |
| Noise | None | Guards within **10 m** investigate; civilians who **see** it panic at once (witness full → they run for help) |
| Event | `takedown {by, target, silent: true}` | `takedown {by, target, silent: false}` |

- The target is **OUT** (lying down, "Zzz") for **45 s** [call]. When the time is up:
  - a **guard** wakes and immediately raises the alarm ("A guard came round and called it in!");
  - a **civilian** wakes and runs for help (RUN), or panics if the alarm is already on.
- **Tie** an out-cold person (hold E, **3 s**, one person) and they stay out for good: guards become TIED, civilians become TIED (the existing hostage state). A tied guard can be untied (3 s). Untied, he raises the alarm at once.
- **Drag** (T) works on out-cold and tied guards and civilians, using the hand slot and carry speed, as for tied hostages today.
- Guards can't be taken down **during the alarm** (they're chasing). Civilians can.

### Bodies

- A patrolling guard who sees an **out-cold or tied person** (guard or civilian) builds suspicion as fast as seeing the crew up close, and full suspicion raises the alarm: "A guard found someone tied up!" [call]. *This replaces "guards ignore hostages" from the levels spec.* Hiding hostages from guards now matters during stealth; once the alarm is on, nobody cares.
- A civilian who sees a body fills their witness meter (they run for help).
- Bodies in the **hostage area** aren't exempt during stealth: hide them somewhere guards don't walk.

### Pay phones

- Each target has **one pay phone** [call]:
  - bank: on the hall's east wall;
  - Jewelry Store: outside the front door, on the side street;
  - casino: by the bar;
  - depot: in the guard booth;
  - training warehouse: by the office.
- A civilian in **RUN** heads for whichever is nearer and reachable: a **working pay phone** or a guard (as today).
- At the phone they **call** for **4 s** (a "📞" over them; interruptible by grabbing or taking them down). When the call completes:
  - the alarm is raised: "A civilian called the police!";
  - the police are already on their way: the timer starts **20 s** shorter than the tier's police time [call];
  - event `police_called {civilian}`.
- **Cutting the line** (hold E on the phone, during the heist):
  - with **bolt cutters**: "Cut the phone line", 1 s, quiet;
  - without: "Rip out the phone", 2.5 s, noise within 8 m.
  - A cut phone shows a dangling cord, and stays dead until Play again. Event `phone_cut {by, loud}`.

### Guard radios

> **Removed (2026-11-29):** the owner asked to drop radio check-ins. The section below is kept for the record; nothing in the game uses it.

- Dispatch checks in with each guard every **60 s**, staggered so they don't all come at once.
- A guard who's **out or tied** can't answer: his radio **squawks** (a "📻?" over him, and a crackle sound).
- The crew has **15 s** to answer it: hold E on him for **2 s**, "Answer his radio ("All clear")". After that the check-in passes, until the next one.
- Unanswered → the alarm: "Dispatch lost contact with a guard!".
- Radios stop once the alarm is on.

### Saboteur, objectives

- **Sabotage tasks** (every level, alongside the existing ones): "Untie a guard: he calls it in.", "Leave a body where a guard will find it.", "Make sure the pay phone stays connected.", "Let a guard's radio go unanswered."
- **Objectives**:
  - **Loyal** `silent_pro`: "Take down 2 people silently."
  - **Loyal** `line_cutter`: "Cut the phone line before anyone calls."
  - **Chaos** `brawler`: "Take someone down the loud way."
  - **Chaos** `radio_voice`: "Answer a guard's radio."

## Testing

- `test_takedowns.gd`:
  - silent only from behind and unseen; brute anywhere;
  - empty hands; ranges; no alarmed guards;
  - out-cold timer → a guard alarm / a civilian run;
  - tie keeps them out; untie a guard → alarm;
  - drag guards; brute noise and witnesses.
- `test_bodies.gd`: a guard who sees a tied civilian or downed guard → suspicion → alarm; a civilian sees a body → runs; out of sight is fine.
- `test_pay_phone.gd`:
  - civilians choose the nearer of phone or guard;
  - the call takes 4 s, can be interrupted, and shortens the timer;
  - cut quietly or loudly; a cut phone is ignored; Play again restores it.
- `test_radios.gd`: a downed guard's check-in squawks; answering clears it; silence → the alarm; no radios during the alarm.
- `--dev-tools-run` paths per level stay green; a new `--dev-stealth-run` takes down a guard silently, ties and drags him, answers his radio, cuts the phone, and escapes clean.

## Open questions (playtests)

- Is 45 s out cold too long, or too short to hide a body in?
- Do radio check-ins every 60 s make guard takedowns too risky to be worth it?
