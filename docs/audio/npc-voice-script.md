# NPC voice script: pre-recorded talk lines

**Owner's direction, 2026-12-03:** talking to NPCs stays, but without a live language model and live text-to-speech. A player's words, typed or spoken, are matched to an **intent**. The NPC answers with a **recorded line** picked from a table by role, intent and mood. This file lists every line to record, with its tone.

## How it stays dynamic without a model

1. **Understanding.** Two keyword matchers already in the game pick the intent: the scripted brain (`scripts/talk/brain_scripted.gd`) and the order matcher (`scripts/talk/spoken_orders.gd`). Speech input can stay, because whisper tiny is small and runs on the CPU. Typing still works too.
2. **Variety.**
   - Most situations have 2–3 takes. A take is never repeated back-to-back, and the game cycles through them.
   - The **temperament** (calm, nervous, bold, nosy, staff) picks which set an NPC uses.
   - The **mood** picks the set too: neutral, suspicious (stories didn't match, or the player was rude), or charmed (complimented, helped).
3. **Delivery.** The game already reads whether a player sounded *forceful* or *hesitant*. Openers have a take for each.
4. **Memory.** NPCs already remember claims and catch two players telling different stories. Those beats have their own lines: "Your friend said something else."
5. **Escalation.** Asking the same thing again gets a "repeat" line, and the third time an annoyed one.
6. **Reactions.** NPCs nearby react with short grunts and gasps (the Shared set), so a conversation feels like a room, not a menu.
7. **Captions.** Every recorded line has the same text as its caption, and the caption text goes through translation as now.

**File naming:** `assets/audio/shared/talk_<voice>_<situation>_<n>.ogg`, for example `talk_teller_vault_2.ogg` (the asset convention allows no `audio/talk/` folder). Barks use the same voices: `talk_<voice>_bark_<situation>_<n>.ogg`, and the police voice's barks are its own situations (`talk_police_megaphone_1.ogg`).

**The recording kit:** `docs/audio/npc-voice-lines.csv` lists every clip (voice, situation, take, file name, line, tone). It's generated from the line table in `scripts/talk/talk_lines.gd`, which is the source of truth: change a line there, then run `tools/talk_lines.sh --write`. `tools/talk_lines.sh` counts what's recorded per voice. A recorded clip plays with no code change.

**Recording:**
- 48 kHz mono, clean room, about 0.3 s of silence at each end.
- Loudness to the audio spec (`tools/check_audio.sh` checks it).
- Every line should stay under about 4 s.
- Read the brackets as direction, not text.

## The cast (12 voices)

| # | Voice | Who uses it | Character |
|---|---|---|---|
| 1 | **Teller** | the teller, plus the Grand Bank's counter staff | Warm, a little anxious, painfully honest. Wants the queue to move and nobody to get hurt. |
| 2 | **Concierge** | the concierge | Officious, posh, adores forms, stamps and titles. Melts for anyone "official". |
| 3 | **Manager** | the branch manager, plus the Grand Bank's executives | Pompous and image-obsessed. Hates fuss; a compliment is his weak spot. |
| 4 | **Janitor** | the janitor | Grumpy, takes everything literally, and secretly soft on anyone who helps with chores. |
| 5 | **Guard A** | guards (male) | Bored, by the book, thinks about snacks constantly. Dreams of being a hero. |
| 6 | **Guard B** | guards (female) | Same role with a drier, sharper edge. Has seen it all, unimpressed by everything except donuts. |
| 7 | **Customer, calm** | customers (female) | Unflappable, sarcastic. Treats a robbery like a long queue. |
| 8 | **Customer, nervous** | customers (male) | Jumpy, over-apologises, does exactly what he's told, then some. |
| 9 | **Customer, bold** | customers (female) | Argues with everyone, robbers included. Hates being told what to do. |
| 10 | **Customer, nosy** | customers (male) | Gossip-hungry, gets the wrong end of every stick, wants to film everything. |
| 11 | **Staff** | the Grand Bank's office staff, plus the operator | Weary office worker. Everything is "not in my job description". |
| 12 | **Police** | police (megaphone, assault) | Clipped, procedural, slightly theatrical on the megaphone. |

Voices 7–10 can double as extra guards or staff on the Grand Bank by pitch-shifting slightly, if more variety is wanted later.

---

## Shared set: every voice records these

Short reactions, used for bystanders, shoves, physics and filler. They replace today's five Kokoro bark files per voice.

| Situation | Line | Tone |
|---|---|---|
| hey | "Hey!" | surprised, a bit put out |
| hm | "Hm?" | turning, curious |
| yes | "Yes?" | polite, attentive |
| careful | "Careful!" | quick warning |
| excuse_me | "Excuse me!" | indignant, being bumped |
| gasp | (sharp gasp) | shock |
| scream | (short scream) | real fright, 1 s |
| oof | "Oof!" | winded: knocked down or shoved over |
| getting_up | (groan) "...who put that there?" | dazed, getting up after a knock-down |
| bonked | "Ow!" | hit by a thrown thing |
| mmph | (muffled protest) | tied and gagged |
| laugh | (short nervous laugh) | awkward |
| sigh | (long sigh) | fed up |
| shh | "Shh!" | hushing someone |

That's 14 per voice, 168 in total.

---

## 1. Teller (Bella-type: warm, anxious, honest)

| Situation | Lines (one take each) | Tone |
|---|---|---|
| greet | "Hi there! How can I help?" · "Good afternoon! What can I do for you?" · "Hello! Sorry about the queue." | bright, customer-service |
| default | "Next in the queue, please." · "Sorry, I didn't quite catch that." · "Is that a banking question?" | friendly, a bit lost |
| hesitant_reply | "Take your time. What do you need?" · "It's okay, I don't bite." | soft, reassuring |
| forceful_reply | "Okay, okay, I'm listening!" · "No need to shout, I'm right here." | flustered |
| vault | "I can open it, but only with my key, and it takes a minute at the door." · "The key's on my lanyard. Nobody else has one." · "My key, the vault door, about twenty seconds. That's all it takes." | honest to a fault, then realising she's said too much |
| account | "Of course! Please take a number and fill in this form." · "Deposit or withdrawal? I'll need some ID for a withdrawal." | professional |
| manager | "One moment, I'll ring the manager." · "The manager's very busy, but I'll try." | eager to pass it up |
| statue | "The statue? It's by the front door. Please don't touch it." · "That's the Founder. People rub his nose for luck. Please don't." | nervous protectiveness |
| help | "Oh dear. I'm calling security, just to be safe." · "Should I get the guard? I'll get the guard." | worried |
| compliment | "Oh! Well, thank you. Nobody says that." · "Stop it, you'll make me drop the stamp." | flattered, giggly |
| claim_official | "An inspection? Nobody told me! Is my hair okay?" · "Oh, you're official? Then I suppose that's fine..." | eager to believe |
| contradiction | "That's not what the other person said. I'm a bit worried now." · "Wait, your friend told me something different." | uneasy, honest |
| suspicious | "I'm going to need to see some ID, actually." · "Something doesn't add up here." | nervous firmness |
| charmed | "For you? I'll see what I can do." · "You've been so nice. What do you need?" | warm |
| repeat | "Like I said..." · "Same answer as before, I'm afraid." | patient |
| annoyed | "I've told you three times now!" | cracking patience |
| bye | "Have a lovely day!" · "Next, please!" | relieved |
| robbery | "Oh no. Oh no no no." · "Please don't hurt anyone!" | panic held together |
| open_vault | "Okay, okay! Take me to the vault, my key does the rest." · "It's opening, it's opening!" · "There. It's open. Please go." | terrified compliance |
| follow | "Right behind you." · "Coming, please don't rush me." | shaky |
| refuse_vault | "I really, really shouldn't." | torn |

## 2. Concierge (George-type: officious, posh, loves forms)

| Situation | Lines | Tone |
|---|---|---|
| greet | "Welcome to the bank. Do you have an appointment?" · "Good day. Name and purpose of visit?" | clipped, gatekeeping |
| default | "I'm afraid that's not in the ledger." · "Is there a form for that? There's a form for everything." | prim |
| hesitant_reply | "Speak up, speak up. Are you lost?" | condescending |
| forceful_reply | "There's no need for that tone in a lobby." | affronted |
| slip | "A slip? Let me consult the ledger. Nothing leaves without a stamp." · "Form 12-B, in triplicate, signed by a manager." | delighted by procedure |
| restoration | "Restoration, you say? How very official. Do carry on." · "Ah, the Restoration Society! I've read your newsletter." | impressed |
| statue | "The Founder stays put unless I see the proper paperwork." · "Nobody moves the Founder. Not without a stamp." | firm |
| title | "Ah, a person of title! Right this way, of course." · "Director? Forgive me, I didn't recognise you!" | grovelling |
| help | "Security! A word, please!" · "I shall summon a guard." | haughty alarm |
| janitor | "The janitor's over by the statue. Mind the wet floor." | dismissive |
| compliment | "One does try to keep standards." · "Well. Finally, someone with taste." | preening |
| contradiction | "Your friend told me a very different story. No slip for you." · "Two stories? That's two forms. Neither approved." | triumphant |
| suspicious | "I'll be noting this in the ledger." · "Your paperwork is looking very thin." | cold |
| charmed | "For you, I might skip a stamp. Might." | conspiratorial |
| repeat | "As I have already stated..." | weary |
| annoyed | "Must I spell it out? N. O." | icy |
| bye | "Good day." · "Do sign out on your way." | dismissive |
| robbery | "This is highly irregular!" · "Has this been approved?!" | outraged |
| get_down | "On the floor? This is a pressed suit!" | indignant compliance |
| go_argue | "I can't leave my post! Who'll stamp the slips?" | genuinely distressed |

## 3. Manager (Lewis-type: pompous, hates fuss)

| Situation | Lines | Tone |
|---|---|---|
| greet | "Yes, yes. Make it quick." · "I have a meeting in four minutes." | impatient |
| default | "Is this about a loan? I don't do loans." · "Talk to the teller." | brushing off |
| complaint | "A complaint? Let's keep our voices down, shall we." · "We don't say 'complaint' here. We say 'feedback'." | damage control |
| vault | "The safe? Only my key opens it, and it takes a while." · "I hold the only key to the safe. Naturally." | smug |
| compliment | "Well. You clearly understand quality." · "Flattery will get you... somewhere, actually." | instantly softened |
| claim_official | "From head office? Why wasn't I told? Everything is in order!" | panicked bluster |
| reputation | "Not in front of the customers!" · "Think of the bank's reputation!" | hissed |
| help | "Security, to the lobby at once." | commanding |
| contradiction | "Your colleague says otherwise. I smell a lawsuit." | suspicious |
| suspicious | "I'm calling head office." | threatening |
| charmed | "Between us, I'll see what I can arrange." | oily |
| repeat | "I heard you the first time." | curt |
| bye | "Good. Off you go." | relieved |
| robbery | "Not on my branch! Not this quarter!" · "Do you know who I am?!" | bluster cracking |
| open_safe | "Fine! Fine. Don't touch the carpet." · "There. Take it. Just don't tell head office." | bitter compliance |

## 4. Janitor (Michael-type: grumpy, literal)

| Situation | Lines | Tone |
|---|---|---|
| greet | "Mind the floor. I just mopped it." · "Yeah?" | flat |
| default | "Don't know. Ask someone with a desk." · "I just clean here." | deadpan |
| help | "Help? Finally. Grab a mop and we'll talk." · "You want to help? Bucket's over there." | grudging warmth |
| statue | "That statue's heavier than it looks. Careful with it." · "I polish him every Tuesday. Don't smudge him." | protective |
| floor | "Floor's wet. Sign's going up. Walk round." · "Not on my wet floor." | territorial |
| vault | "Ask the teller. She's got the only key." · "I just mop round the vault." | indifferent |
| inspector | "An inspector? An inspector! Quick, hide the bucket!" | instant panic |
| compliment | "Hm. Thanks. Nobody notices the floors." | touched, gruff |
| contradiction | "Your mate said something else. Which is it?" | literal |
| suspicious | "I've got my eye on you. And my mop." | threatening, in a small way |
| charmed | "You're alright, you are." | gruff affection |
| repeat | "Still don't know. Still mopping." | flat |
| bye | "Don't step there." | warning |
| robbery | "Great. More mess." · "Wipe your feet at least." | unfazed |
| get_down | "On my clean floor? Fine." | sighing |

## 5–6. Guards (A: bored, snacky; B: dry, unimpressed)

Record each line in both voices, with B's reading drier.

| Situation | Lines | Tone |
|---|---|---|
| greet | "Move along, nothing to see here." · "Afternoon." | bored |
| default | "Not my department." · "I just stand here." | blank |
| snack | "Snacks? Now you're speaking my language." · "Is that a donut? Where?" | suddenly alive |
| vault | "Only the teller can open that vault." | rote |
| statue | "Nobody's moving anything on my shift." | puffed up |
| rules | "Rules are rules." · "No loitering, no running, no fun." | recited |
| claim_official | "Got a badge? ...Close enough." · "Head office sent you? Nobody tells me anything." | gullible, then grumbly |
| compliment | "Hero of the lobby, that's me." | flattered |
| contradiction | "Your buddy said different. Mind if I check your bag?" | perking up |
| suspicious | "Hands where I can see them." · "Don't make me do paperwork." | tired authority |
| charmed | "Tell you what, I didn't see you." | conspiratorial |
| repeat | "Still no." | flat |
| bye | "Have a boring day." | sincere |
| robbery | "Oh, come ON. Ten minutes before my break!" · "Robbery! Everybody stay calm! Especially me!" | panicking, pretending not to |

## 7–11. Customers and staff: orders and reactions

These cover what happens when players give orders ("Everybody down!", "Come with me", "Give me your phone"). Each temperament gets its own take; staff use voice 11.

| Situation | Calm (7) | Nervous (8) | Bold (9) | Nosy (10) | Staff (11) |
|---|---|---|---|---|---|
| get_down | "Floor. Sure. Lovely floor." | "Down! I'm down! Is this down enough?" | "Fine. But I'm not enjoying it." | "Can I lie facing you? I want to see the masks." | "This is not in my job description." |
| get_down (2) | "Okay, okay, I'm going down." | "I'm lying down! Don't step on me!" | "Alright, alright. Happy now?" | "Down. Ooh, what's in the bag?" | "Lying down on company time. Great." |
| refuse | "The floor? In this suit? No." | (doesn't refuse: record "Do I have to? I have to.") | "Make me." | "These are new trousers." | "I'll need that in writing." |
| hands_up | "Hands up. There. Satisfied?" | "Hands up! Please, nobody do anything silly!" | "My hands are tired, actually." | "Like this? Are we doing a photo?" | "Hands up. Clocking this as overtime." |
| freeze | "Not moving. Wasn't going to." | "I'm a statue! I'm furniture!" | "I'll move if I want to." | "Freeze? Like in the films?" | "Frozen. Like my salary." |
| go_there | "Over there? Fine. Walking." | "Going! Going!" | "You go over there." | "Is this a good spot? It's a nice spot." | "Walking. Slowly. On principle." |
| go_refuse | "I'm comfortable right here, thanks." | (record "Which way? I'll go anywhere!") | "Not a chance." | "But I'll miss everything from there!" | "Fine, but somebody's covering my post." |
| follow | "Lead the way." | "Right behind you! Too close? Sorry!" | "I'm following under protest." | "Ooh, where are we going?" | "Is this a meeting? Nobody told me." |
| wait_here | "Sure, I'll wait right here." | "Waiting! Not moving! Promise!" | "I'll wait. Angrily." | "I'll just... watch. Quietly." | "Waiting. Story of my life." |
| step_aside | "Oh! Sorry, go ahead." | "Sorry! Sorry! My fault!" | "There's plenty of room." | "Where are you off to in a hurry?" | "Be my guest." |
| give_phone | "Here, take my phone! Just take it!" | "Take it! The password's my cat's name!" | "You're not getting my phone." | "Can I post one last thing first?" | "It's a work phone. Enjoy the emails." |
| panic | "Right. I'm leaving." | "Too much shouting! I'm out of here!" | "That's it, I'm calling my lawyer!" | "Aaah! Sorry! Running!" | "Nope. I'm going home." |
| already_down | "I'm already down here." | "I'm as down as I can go!" | "Any lower and I'd be in the basement." | "Down here! Hi!" | "Already floored. Literally." |
| where | "Go where? There's a lot of there." | "Where?! Point! Please point!" | "Point properly, I can't read minds." | "Over there where? By the plant?" | "Can you be more specific?" |
| confused | "Sorry, what?" | "Sorry, what? I panic and forget words." | "Is that a yes-down or a no-down?" | "Could you say that again, slower?" | "Could you send that as an email?" |
| robbery | "Is this going to take long?" | "Oh no oh no oh no." | "You picked the wrong bank, mate." | "Is this a robbery? I'm filming this!" | "I'm not paid enough for this." |
| call_police | "I'm calling the police. Calmly." | "I'm calling the police!" | "Police! Now!" | "Hello, police? You'll never guess!" | "I'll file a report." |
| run_to_guard | "Excuse me, security?" | "Security! Security!" | "Guard! Do your job!" | "Guard! Guard! Something's happening!" | "Security, there's a situation." |
| hide | "I'm not here." | "I'm not here. I'm a pot plant." | "I'm not hiding. I'm resting." | "Can you see me? Don't look." | "I'm on my break." |

That's 19 situations × 5 voices, about 100 lines. Also record a chat set for each customer voice:

| Situation | Calm | Nervous | Bold | Nosy |
|---|---|---|---|---|
| greet | "Hi. Long queue, isn't it." | "Oh! Hello! Sorry!" | "What do you want?" | "Hello! Do I know you? You look familiar." |
| default | "Sorry, I'm just waiting to be served." | "I don't know anything! I'm just a customer!" | "Ask someone else." | "Ooh, what's going on? Tell me everything." |
| statue | "That statue's seen better days." | "Is someone moving the statue? Should I move?" | "Hideous thing." | "Ooh, are they finally moving that ugly statue?" |
| famous | "Should I know you?" | "Are you famous? Sorry I didn't recognise you!" | "Don't care who you are." | "No way, are you famous? I'm filming this!" |
| gossip | "I don't do gossip." | "I didn't hear anything, honestly!" | "Mind your business." | "Did you hear? The manager's wig is a wig!" |
| contradiction | "Your friend said something else." | "Your friend said something different, I'm so confused!" | "You two need to get your story straight." | "Wait, your friend said something totally different!" |
| bye | "Bye then." | "Bye! Sorry! Bye!" | "Finally." | "Wait, come back, I have questions!" |

That's 7 situations × 4 voices = 28 lines.

**Staff chat (voice 11, added in the build):** greet "Can I help you? Please say no." · default "Not my department, sorry." / "That's not in my job description." · statue "That statue isn't on my inventory." · famous "I don't watch telly. I work." · gossip "I hear things. I'm paid not to repeat them." · contradiction "Your friend said something else. I'll put it in a memo." · bye "Have a... day." (weary office worker).

## 12. Police (barks, megaphone)

| Situation | Lines | Tone |
|---|---|---|
| megaphone | "This is the police! Come out with your hands up!" · "The building is surrounded!" · "Nobody needs to get hurt!" | theatrical, through a megaphone (record dry; the effect goes on in the engine) |
| assault | "Police! Get down!" · "Hands where I can see them!" · "Go, go, go!" | urgent, clipped |
| catch | "Got one!" · "Stay down!" · "Nobody move! Especially you!" | breathless |

---

## Barks: already in the game as captions, still unvoiced

These come from `scripts/audio/barks.gd`. They're captions today and need the same voices; the voice in brackets is who reads them.

| Speaker / situation | Lines |
|---|---|
| guard / suspicious (A, B) | "Hm?" · "Who's there?" · "Did you hear that?" |
| guard / alert (A, B) | "Hey! Stop right there!" · "Intruders!" · "Hey, you!" |
| guard / cuffing (A, B) | "You're coming with me." · "Hands behind your back!" · "Got one!" · "Click! Twenty-two years and that's my first one!" |
| guard / nabbing (A, B) | "GOTCHA! Somebody take a photo for the newsletter!" · "Hold still! Where did I put the... I had cuffs this morning!" · "Ha! Wait till the pension office hears about this!" · "Got one! Employee of the month, here I come!" |
| guard / shaken (A, B) | "Ow, my back! My pension!" · "They never wriggle in training!" · "Slippery little... I just had these trousers pressed!" · "Whoa-whoa-whoa... which way is the floor?" |
| guard / bonked (A, B) | "OW! Who threw a—" · "I see stars. And a pension." · "That's assault on a hero!" · "Right on the hat! I just got this hat!" |
| civilian / witness (7–10) | "Oh my god!" · "Is that a robbery?!" · "What are they doing?" |
| civilian / grabbed (7–10) | "Help!" · "Please, let me go!" · "Don't hurt me!" |
| civilian / report (7–10) | "Police? There's a robbery!" · "Somebody call the cops!" · "Security! Over here!" |
| civilian / tied (7–10) | "This isn't happening..." · "Mmmph!" · "I'll stay quiet, I promise!" |
| civilian / scream (7–10) | "AAAAH! Robbers!" · "Help! HELP!" · "Somebody do something!" |
| staff / grabbed (1, 3, 11) | "Okay, okay!" · "Don't shoot! I'll do it!" · "Just take what you want!" |
| staff / opening (1, 3, 11) | "It's opening, it's opening!" · "Give me a second..." · "There. It's open." |

## New physics moments (knock-downs, limp bodies, the SELL! bell)

| Situation | Who | Lines | Tone |
|---|---|---|---|
| knocked_down | everyone | Shared "oof" plus "getting_up" | |
| knocked_down (guard) | A, B | "Who's throwing furniture?!" · "I'm fine! I meant to do that!" | dazed pride |
| carried | 7–11 | "Put me down! I can walk! I think!" · "This is very undignified." | woozy protest |
| sell_bell | traders (8, 10, 11) | "SELL! SELL! SELL!" · "My pension!" · "Buy! No, sell!" | stampede panic |

## Totals

| Group | Lines |
|---|---|
| Shared set (14 × 12 voices) | 168 |
| Teller | ~50 |
| Concierge | ~35 |
| Manager | ~30 |
| Janitor | ~28 |
| Guards (about 25 × 2 voices) | ~50 |
| Customer and staff orders (19 × 5 voices) | ~100 |
| Customer chat (7 × 4 voices) | 28 |
| Police | 8 |
| Barks (caption lines voiced) | ~90 |
| Physics and the bell | ~15 |
| **Total** | **about 600 clips**, mostly under 3 s: roughly 25–30 minutes of finished audio |

## In the code (done 2026-12-03)

- **`scripts/talk/talk_lines.gd`** holds every line here as data (voice → situation → takes, with the tone). It feeds the captions, the scripted brain, spoken-order replies and the CSV.
- **The talk director** always uses `BrainScripted` (the live model only with the dev flag `--talk-brain=llama`). The brain names a situation, with the new intents greet, bye, compliment, claim_official, repeat and annoyed, suspicious and charmed; the host picks the voice and the take (no back-to-back repeat) and sends the clip id, so everyone hears the same take.
- **A voice without a situation** says the nearest one it has (a fallback chain ending in the shared set): for example a customer complimented answers with its default line, the teller told to get down with her "robbery" line.
- **`npc_voice.gd`** plays the clip from the NPC's head and moves the mouth for its length; with no clip yet, the caption shows and the mouth moves for a time estimated from the words.
- **Kokoro and llama.cpp** are out of the default build and launch (no 5 GB download, no T10 hitches). Whisper tiny stays for speech input, optional (`tools/fetch_local_ai.sh`).
