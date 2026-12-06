class_name ManualNotes
extends RefCounted
## The notes somebody scribbled in the margins of Heisting for Dummies (#571):
## one tip per vault-route step (GBVaultRoutes and HSVaultRoutes ids), in the previous owner's
## handwriting, plus the reader's own marks on the current, done and skipped
## steps. ManualView writes them beside each step. A data table: extract.py
## collects every line for translation.

## Step id -> the margin note. Short: two lines of handwriting beside a polaroid.
const NOTES := {
	"van": "Engine running. Do NOT let Rook drive.",
	# High Street (#609): HSVaultRoutes' steps.
	"cu_front": "Queue like you mean it. Nobody suspects a queue.",
	"cu_rota": "The fridge. Behind the takeaway menus.",
	"cu_badge": "Locker number's on the ROTA. Not guessing again.",
	"cu_teller": "You're on the rota now. Look new. Look lost.",
	"cu_viewing": "Book it as Mr. Smith. Everyone is Mr. Smith.",
	"cu_code": "Back page of the safe book. Copy it neatly!",
	"cu_console": "Security room, first floor. Type, don't mash.",
	"cu_manager": "He thinks we're head office. KEEP it that way.",
	"cu_cage": "Key by the counting machine. Don't count it.",
	"cu_out": "Yard, dock, van. Wave at nobody.",
	"ns_hatch": "Peas first. ALL the peas. Then the ladder.",
	"ns_tunnel": "Follow the draught. Mind the cart. Don't sneeze.",
	"ns_breaker": "One minute of dark cameras. Not two. ONE.",
	"ns_window": "Filed under T. For Time. Or Tuesday.",
	"ns_slip": "Watch the clocks. Go when it opens. GO.",
	"ns_digit_desk": "Sticky note. Of course it's a sticky note.",
	"ns_digit_mtg": "Whiteboard, bottom corner, under 'synergy'.",
	"ns_digit_lng": "Under the decanter. Don't drink the decanter.",
	"ns_digit_cnt": "Birthday list. Happy birthday, Doreen!",
	"ns_dial": "Records have the last digit. Dial ALL three.",
	"ns_cutters_boi": "Pipe rack, boiler room. Warm handles.",
	"ns_cutters_cst": "Behind the coal. Wash hands after.",
	"ns_out": "Stairs, dock, yard, alley. Tiptoe with the bags.",
	"fd_gate": "Stand BACK from the charge. Further. More.",
	"fd_alarm": "Break the glass. Act surprised.",
	"fd_jam": "Jammer on the panel. The gate sulks, then gives.",
	"fd_timelock": "Loud. Very loud. Earplugs in the van.",
	"fd_door": "Drill or charge. Not both. NOT both.",
	"fd_cage": "Cutters through the cage. Bag the shiny stuff.",
	"fd_news": "Smile for the news van. Then give them a bag.",
	"fd_out": "Out the front with the evacuees. Don't stop for selfies.",
	"st_front": "Smile. Customers smile. Probably.",
	"st_rota": "Rota's on the fridge. Don't eat the yoghurt.",
	"st_diary": "Diary's in the top drawer. Ignore the doodles.",
	"st_badge": "The ROTA says which locker. Read it first!!",
	"st_teller": "She likes compliments. Not about the vault.",
	"st_escort": "Masks OFF for this one. Look boring.",
	"st_frisk": "Ask nicely. Then ask less nicely.",
	"st_code": "Code's in the desk diary, back page.",
	"st_controller": "Type the code slowly. No laptop needed!",
	"st_inspection": "Check the diary for the time. Be early.",
	"st_swipe": "One at a time!! Outer door shuts first.",
	"st_president_key": "Desk, or his pocket if he's in. Sorry, sir.",
	"st_cabinet_arm": "Key cabinet, left of the rifles. Don't touch the rifles.",
	"st_cabinet_cmp": "Hook by the door. Easiest key all night.",
	"st_cabinet_brd": "The box CHIMES. Grab it and walk away fast.",
	"st_drill": "Heavy. Two hands. Builders won't miss it.",
	"st_manager": "Walk him ALL the way down. He wanders.",
	"st_two_keys": "Count of three. Agree what 'three' means.",
	"st_thermal": "Mind the heat. Then heave the wheel.",
	"st_parcel": "Before he sorts the post! He's quick.",
	"st_clerk": "Key's on the wall. Leave the coins.",
	"st_cage": "Gold is heavy. Use the cart. Knees!",
	"st_hoist": "Gold rides, you walk. Meet it upstairs.",
	"qp_cellar": "Street hatch by Penny's. Mind your head.",
	"qp_subway": "Across the road. The tunnel smells. Sorry.",
	"qp_ramp": "Crouch the whole way. Barrels roll.",
	"qp_tunnel": "Keep going. It ends. Eventually.",
	"qp_window": "Wait for the window. Then GO.",
	"qp_breaker": "Big lever on the roof. Then it's dark.",
	"qp_switch": "Lasers off. Tell everyone. Loudly. Quietly.",
	"qp_hatch": "Crawl! Before the lasers come back.",
	"qp_digits": "One digit per desk. Write them down!",
	"qp_plaque": "The plaque has a digit. Nobody reads plaques.",
	"qp_manual": "The vault maker's manual. Not this one.",
	"qp_drill": "Heavy. Two hands. Builders won't miss it.",
	"qp_dial": "Left, right, left. Or right, left, right.",
	"qp_thermal": "Slow and quiet. Hot. Don't lick it.",
	"qp_spur": "Drill from the tunnel side. Bring snacks.",
	"qp_cutters": "Top shelf in the stores. Big red handles.",
	"qp_cage": "Snip snip. Gold!",
	"qp_counterweight": "Coin sacks on the weight. Physics!",
	"qp_hoist": "Gold goes up, you go up. Meet in the bay.",
	"ci_bay": "Stand BACK. Further. Further than that.",
	"ci_bell": "Everyone loves lunch. Ring it and hide.",
	"ci_chandelier": "Nobody under it. Probably nobody.",
	"ci_card": "Thump it. Harder. It owes you.",
	"ci_shaft": "Ladder's rusty. Don't look down.",
	"ci_flood": "Wellies recommended.",
	"ci_panel": "Jam it with anything. A shoe works.",
	"ci_crack": "Crack it, then ALL heave together.",
	"ci_drill": "Drill, then ALL heave together.",
	"ci_spur": "Drill through. Loud is fine tonight.",
	"ci_bars": "Pass it through the bars. Don't drop it on toes.",
	"ci_chopper": "Wave at the camera! Smile for the news.",
	"ci_skip": "Drop the bags down the court. Someone catch!",
	"ci_loot": "Two bags. TWO. Then leave.",
	"ci_rope": "Wheee! Gloves on for the rope.",
}
## A step with no note of its own.
const FALLBACK := "You've got this. Probably."
## The reader's marks.
const HERE := "YOU ARE HERE"
const DONE := "done!"
const SKIPPED := "skipped. never mind."
const OWNER := "property of THE CREW. hands off!"
const TONIGHT := "tonight:"
const LAST_WORD := "Now GET IN THE VAN. Don't wave at the cameras."
const TURN := "{line_next}: turn the page"


## The margin note for a step id, translated. Pure.
static func note_for(id: String) -> String:
	return I18n.t(NOTES.get(id, FALLBACK))
