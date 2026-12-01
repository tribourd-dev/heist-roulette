# Achievements

22 Steam achievements (#90), defined in `scripts/gameplay/achievements.gd` (`Achievements.LIST`). The API names below must be created in Steamworks (App Admin → Stats & Achievements) with the same names, once the game has its real App ID: Valve's test app 480 doesn't know them, so on 480 they're only saved in the profile.

| API name | Name | How |
|---|---|---|
| FIRST_SCORE | First Score | Escape with the crew. |
| CAREER_CRIMINAL | Career Criminal | Escape with the crew 25 times. |
| GHOST | Ghost | Win as crew without the alarm ever going off. |
| NO_ONE_LEFT_BEHIND | No One Left Behind | Win with every crew member in the van. |
| HEAVY_LIFTER | Heavy Lifter | Secure 5 loot bags yourself in one heist. |
| PASS_IT_ON | Pass It On | Take a loot bag from a teammate. |
| HOUDINI | Houdini | Get freed after being caught or tied, then escape. |
| CROWD_CONTROL | Crowd Control | Tie up 3 people in one heist. |
| PHOTO_FINISH | Photo Finish | Escape with less than 10 seconds on the police timer (not during the assault). |
| HOT_EXIT | Hot Exit | Escape during the police assault. |
| SAFECRACKER | Safecracker | Drill open a vault or a safe. |
| LIGHTS_OUT | Lights Out | Turn off the security cameras. |
| HARD_BOILED | Hard Boiled | Win as crew on Hard. |
| WORLD_TOUR | World Tour | Escape from every target. |
| INSIDE_JOB | Inside Job | Win as the saboteur. |
| MASTERMIND | Mastermind | Win as the saboteur 10 times. |
| DOUBLE_AGENT | Double Agent | Secure a loot bag yourself and still win as the saboteur. |
| BETTER_LUCK_NEXT_TIME | Better Luck Next Time | Lose as the saboteur. |
| MODEL_EMPLOYEE | Model Employee | Complete a loyal objective. |
| AGENT_OF_CHAOS | Agent of Chaos | Complete a chaos objective. |
| OVERACHIEVER | Overachiever | Complete 25 objectives. |
| BIG_SPENDER | Big Spender | Buy your first unlock. |
| MADE_MAN | Made Man | Reach crew rank 10. |

## How it works

- The host counts what each player did during the heist from `heist_event`s and, after the reveal, sends each player only their own facts. Each player then combines them with their payout and profile, saves what they earned in `profile.achievements`, and sends the whole list to Steam (so anything earned while Steam was off catches up).
- Nothing is unlocked during a heist, so an achievement popping up can't give away a role.
- Adding one: an entry in `LIST`, a rule in `earned()`, a case in `tests/unit/test_achievements.gd` (the "every listed achievement can be earned" test fails until it's reachable), a row here, and the same API name in Steamworks.

## In game (#277)

The main menu's **Achievements** button (and one in the Locker) opens `scripts/ui/achievements_screen.gd`: every achievement from `Achievements.LIST`, unlocked ones from the local profile (`Profile.data.achievements`, so it works on LAN and dev builds without Steam), and progress for the counted ones (`AchievementsScreen.COUNTED`). The results screen's UNLOCKED block lists what a heist just unlocked. Weekly challenges (`scripts/gameplay/challenges.gd`) show under the list and on the menu.

