# The Lineup: point at the saboteur before the reveal (design)

**Why.** The heist is built around a hidden saboteur, and some heists have none (`Objectives.NO_SABOTEUR_CHANCE`, 20 %). Yet the crew can't act on a suspicion: they argue over voice, then the reveal tells them, and being right earns nothing. The Lineup turns that argument into a short, loud, rewarded moment at the end of every heist. It's the friendslop beat, and it costs no art.

**Goals:**
- A guess before every reveal: who was it, or "nobody".
- Being right pays.
- Fooling the crew pays the saboteur.
- Framing an innocent is funny, not punishing.

**Non-goals:**
- Voting mid-heist: that's the "Freeze!" idea, not this.
- Kicking or eliminating anyone.

**Anti-goals:**
- A vote that drags. It's 15 s, and it ends early once everyone has voted.
- A vote that leaks the saboteur. Everyone votes, the saboteur included, and ballots stay hidden until the reveal.

## Rules

- **When:** the heist ends (escaped or failed). The host opens the Lineup before the reveal, and the results screen waits behind it.
  - It lasts `LINEUP_TIME` = 15 s, or ends as soon as every voter has voted.
  - The reveal and the payouts follow, carrying the Lineup's result.
- **Who votes:** every player still in the game with a body. Spectators and leavers don't; tutorial bots don't.
  - The saboteur votes too, so not voting isn't a tell.
- **When there's no Lineup:**
  - the tutorial and the practice warehouse;
  - fewer than 3 players (with 2 there's nothing to deduce);
  - the scripted dev runs.
- **The ballot:** each player picks one other player, or "No saboteur". They can change their pick until the time runs out. The screen shows how many have voted, not who for.
- **The verdict:** counted from the crew's ballots only. The host knows who the saboteur is, so the saboteur's own vote never tips it.
  - **Caught:** most of the crew named the real saboteur. If the saboteur won, their win pay is halved.
  - **Framed:** most of the crew named an innocent player. That player gets the "Framed" award, and the saboteur gets `MISDIRECTION_BONUS`.
  - **Nobody, and right:** there was no saboteur and most of the crew said so.
  - **Split:** no majority. Nothing extra happens.
- **Personal pay:** every crew member whose own pick was right gets `RIGHT_GUESS_CASH` = $500 and `RIGHT_GUESS_XP` = 50, whatever the verdict.
- **The reveal shows each ballot** ("Mo → Ace") and the verdict line, and the blooper reel gains lines: "The crew pinned it on Ace. It was Mo all along." / "Mo got caught red-handed." / "Everyone suspected everyone. There was no saboteur."

### Values to tune

| Value | Setting |
|---|---|
| `LINEUP_TIME` | 15 s |
| `RIGHT_GUESS_CASH` | $500 |
| `RIGHT_GUESS_XP` | 50 |
| `MISDIRECTION_BONUS` | $750 |
| Caught saboteur's win pay | × 0.5 |

## Approaches

1. **A separate screen between the heist and the results** (chosen). The host runs the timer and the tally, and the results screen opens on the reveal as today, just later. This is the clearest moment, and it reuses the results screen unchanged.
2. **A vote panel on the results screen itself.** Less code, but the payout would change after it's shown, and the reveal would come before the vote. That kills the tension.
3. **A vote in the van as you leave.** It's diegetic, but busted heists have no van moment, and it rushes the escape.

## Shape

- `scripts/gameplay/lineup.gd` (`Lineup`):
  - host: `start(voters, saboteur)`, `vote(peer, pick)` (an RPC), the timer, and an early end;
  - pure rules: `verdict(ballots, saboteur)`, `right_guessers()`.
- `scripts/ui/lineup_screen.gd`: the countdown, one button per suspect plus "No saboteur", and how many have voted. Built in code; gamepad focus.
  - *2026-12-03:* the ballot is a mugshot line-up: the suspects stand against the police height chart with name placards (the crew photo's stage, `scripts/ui/photo_stage.gd`, posed by `CrewPhoto.lineup_photo()`: placards only, nothing that hints at the saboteur). Click a suspect to vote for them (an arrow marks the pick); the name buttons stay for gamepad and keyboard.
- `Roles._on_heist_ended`:
  - if a Lineup applies, start it and build the reveal and payouts when it ends;
  - the reveal carries `lineup` {ballots, verdict};
  - `payout_context` passes it to `Progression.payout` for the new lines.
- Blooper reel: the "Framed" award and the verdict lines.
- `--dev-lineup-vote=PEER|none`: a scripted ballot for headless runs.

## Tests

- GUT:
  - the verdict: caught, framed, nobody, split, and the saboteur's vote not counting;
  - the right guessers;
  - payouts: the right-guess pay, the halved win, the misdirection bonus;
  - who votes, and when it's skipped;
  - the early end when everyone has voted;
  - the reveal carrying the ballots.
- A scenario with real input on the results path: 3 players (the host plus two stand-in bots), the host clicks a suspect, and the reveal and payout show it.
- A two-instance run: two humans and a bot each vote, and both see the same verdict.

## Left to the builder

- The look of the screen, which must fit the results screen's style.
- How ballots are worded in the reveal.
