extends RefCounted
## a11y496: the on-screen texts written on 2026-12-21 (from every batch of that day, merged or queued), each with the
## longest names and numbers it can carry in level 1. Used by a11y496_sweep.gd only; the game never reads it.
const WIDE_OBJECTIVE := "Hold the bots back while Dodger cuts the gate lock"      # a1047: the widest card, on one line
const LONG_OBJECTIVE := "Find Dodger on top of the scrap pile (WASD to run, Space to jump)"
const LONG_LINE := "Lost property now holds four hundred suitcases, nine hats, and one gentleman. Please collect your gentleman."

const TOASTS := [
	["NO HOOK IN REACH", "Face a glowing hook ring above you, up to 15 m away, and press D-PAD RIGHT."],
	["HOOK TOO HIGH", "This hook ring is too far above you. Climb closer to it, then press D-PAD RIGHT."],
	["GIZMART: HULL PLATE MK II IN REACH", ""], ["GIZMART: RATCHET HANDLE IN REACH", ""],
	["GIZMART RESTOCKED", "SPARK WRENCH, SCRAP MAGNET, RATCHET HANDLE, HULL PLATE MK II"],
	["GIZMART RESTOCKED", "TORQUE GRIP, HEAVY HEAD"],
	["FIX-IT FUND OPEN AT GIZMART", "PLAZA FOUNTAIN, MARKET AWNINGS, DOCK LAMPS"],
	["SNOOP CAM  1/6", ""], ["SNOOP CAM  5/6  LAST ONE: FREIGHT GANGWAY", ""], ["SNOOP CAM  5/6  LAST ONE: FREIGHT APPROACH", ""],
	["SNOOP CAM  5/6  LAST ONE: PLAZA WEST ROOF", ""], ["SNOOP CAM  5/6  LAST ONE: LANTERN BRIDGE", ""], ["SNOOP CAM  5/6  LAST ONE: PLAZA VIADUCT", ""],
	["LUCKY WASHER  1/17", "Lucky! More are tucked into nooks all over town."],
	["+2 CHROME NIBS", "Rare parts for weapon mods."],
	["ROOF GARDENS ARE BREATHING AGAIN", ""], ["MARKET TERRACE IS BREATHING AGAIN", ""], ["CARGO DOCKS ARE BREATHING AGAIN", ""],
	["DISH 1/3 - SIGNAL CRACKLING", ""], ["DISH 2/3 - LAST CRANK IS UP THE SPIRE", ""], ["DISH 2/3 - LAST CRANK IS ON THE DECK", ""],
	["THE CITY IS YOURS", "24 things left. Q: Ping finds the nearest. Pause > Level Progress shows where."],
	["THE CITY IS YOURS", "1 thing left. Pause > Level Progress shows where."],
	["FREIGHT GANGWAY: ALL FOUND", "Nothing left to turn up here."], ["CRANE YARD: ALL FOUND", "Nothing left to turn up here."],
	["RED RING = BOOM", "Step out of the ring, or swing first (F): the wrench bats the Roller back at its friends."],
	["RED RING = BOOM", "Step out of the ring, or swing first (MIDDLE MOUSE): the wrench bats the Roller back at its friends."],
	["DRONES GO TINK!", "Plating shrugs off drones. Lob a thump-bomb (4) or wrench it (F)."],
	["BUNCHED UP!", "Lob a thump-bomb into the pack (4)."],
	["GLIDE", "Hold SPACE after the boost to glide and sink slowly across gaps."],
	["GLIDE", "The boost glides on its own. Press SPACE again to drop."],
	["TURN THE YARD ON IT", "Its magnet over a blue ring? Hit the magnet box. Striped ring over the crane? Shoot the latch."],
]
const BANNERS := [
	["GATE OPEN", ""], ["OVERTIME!", "The deck's going live: stand on a dark plate or get up high!"],
	["SKYHARBOR COMPLETE", "Every washer, job and find. Not a bolt out of place!"],
]
const OBJECTIVES := [
	"Find Dodger on top of the scrap pile (WASD to run, Space to jump)", "Climb up to Dodger (WASD to run, Space to jump)",
	"Cross the Freight Gangway to the Cargo Docks", "Head on into the Cargo Docks", "Cross the plaza and climb to the Market Terrace",
	"Swing across the promenade hooks to the Signal Mast", "Take the catwalk and the cable to the relay pylon",
	"Ride the pylon lift, then swing to the dish deck", "Turn the three dish cranks", "Hold the bots back while Dodger cuts the gate lock",
	"Ride the conveyor into Container Row", "Clear Container Row to open the Crane Yard",
	"Whack a breaker, keep bots off it (1 of 3 online)", "Ride the rail out to the next breaker (1 of 3 online)", "Whack the last breaker (2 of 3 online)",
	"Turn the three dish cranks (0 of 3 turned)", "Turn the other two dish cranks (1 of 3 turned)", "Turn the last crank on the deck (2 of 3 turned)",
	"Climb the spire to the last crank (2 of 3 turned)", "Skyharbor is free: explore!", "Skyharbor is free, and you found it all",
	"Skyharbor is free. 24 things left to find", "Container Row: 12 washers, 4 pages, 2 jobs, 3 finds left",
	"Freight Gangway is done. Next: Market Terrace, 12 left", "Market Terrace is done. 24 left elsewhere",
]
const PROMPTS := ["E   SHOP", "E   SWING", "MIDDLE MOUSE   SHOP"]
const JOB_LINES := ["1200 SPROCKETS   GOLD: WASHER", "BEST 0:42.75   GOLD: WASHER", "BEAT YOUR BEST: 0:42.75", "REMATCH: DRONE AT GOLD PACE",
	"DRONE LEADS BY 128 M   LANDS IN 42.8 S", "YOU LEAD BY 128 M   LANDS IN 42.8 S", "NECK AND NECK   LANDS IN 42.8 S", "THE DRONE LANDED FIRST",
	"STAMPS 12/12   HORN 0:42   GOLD 0:36"]
const PIECE_LINES := ["Smash the clamps: 3 left", "BOT OVER THE LINE! Dodger can't cut.", "Keep the bots behind the glowing line."]
const RESULTS := [["TOWED BACK", "Smash all three clamps before the clock runs out."], ["TRY AGAIN", "OUT OF TIME"],
	["TRY AGAIN", "FALSE START! WAIT FOR GO"], ["THE COURIER WON", "IT FLIES AT GOLD PACE  -  BACK ON THE PAD"]]
const SHOP := [
	"Wrench ready in 0.75 s instead of 1.15 s. SPACE and it's yours.", "Wrench hits and slams land 25% harder. SPACE and it's yours.",
	"You need 1,480 more sprockets. Wrench ready in 0.75 s instead of 1.15 s.", "You need 1480 more sprockets. No use yet: the Arc Lancer needs no ammo. Get a second blaster first.",
	"You need 1480 more sprockets. 30% more rounds in every blaster that uses ammo.", "You need 1480 more sprockets. Gliding sinks 2.1 m a second instead of 3.",
	"Ammo topped up for 480 sprockets. NEW STOCK! You can afford the HULL PLATE MK II right now.", "Ammo topped up for 480 sprockets. NEW STOCK! You can afford any one of 7 things right now.",
	"Ammo topped up for 480 sprockets. NEW STOCK! Next up: HULL PLATE MK II, 1480 sprockets to go.", "Ammo topped up for 480 sprockets. You own every part on this shelf. Gizmart is speechless.",
	"New on the shelf: RATCHET HANDLE. Wrench ready in 0.75 s instead of 1.15 s.",
	"Slot 4 opens when the SCATTER BLOOM reaches V5. Keep using it!", "You need 3 more Chrome Nibs. Secret caches, Gripes and side job golds pay nibs.",
	"You need 3 more Chrome Nibs for OVERCLOCKED COILS. Secret caches, Gripes and side job golds pay nibs.",
	"You need 1480 more sprockets for the HULL PLATE MK II. Smash crates, beat bots and poke around for finds.",
]
const SETTINGS := ["flashing", "hold_fire", "hold_aim", "hold_wheel", "hold_jump"]
const DIFFICULTY := [
	"Softer hits, bots that take turns, a bigger hull, and checkpoints that patch you up.", "The way it was built to be played.",
]
const MOVES := [
	"After the jetpack jump, keep holding jump to glide down slowly.", "Press fire again while a thump-bomb is in the air to pop it over the bots' heads.",
	"Hold fire on bots to lock on, then let go to send Seeker Hive drones after every lock.",
	"A wrench hit rattles a bot: while the stars spin, blaster hits land 50% harder.",
]
const BOTS := [
	"Tapes itself to another bot: patches it up and soaks up your bolts. Hit the drone first (one hit snaps the tape), or wrench the bot to pop the bubble.",
	"Hides behind a wall of magnet scrap: bolts CLANK off the front. Get around the side, wrench the wall apart, or dodge its throw (leave the red rings) and hit it while its magnet is empty.",
	"Three hard-hats build barricades and fire rivets over them. Get around the side, and move when a hat lamp flares.",
	"Not met yet. Its tips go here once you run into one.",
]
const SHELF := [
	"A solid lump of foundry iron on the end. Wrench hits and slams land 25% harder.",
	"Click-click-WHACK. A ratchet handle cuts the wrench's cooldown again. Fits over the grip.",
	"Copper coils from a Skyharbor fridge. Heat builds 25% slower, so you fire longer before it overheats.",
]
const SPOKEN := [
	"Attention, Skyharbor. The emergency is over. You may now stop screaming. Sir. You may stop now.",
	"All evacuation flights are now arrivals. Welcome home. If your luggage is growling, it is not your luggage.",
	"Foreman Grudd's parking permit has been revoked. His crane has also been... unparked.",
	"The Skyharbor Authority thanks the mechanic in the round helmet. A plaque has been requested. A small one.",
	"Lost property now holds four hundred suitcases, nine hats, and one gentleman. Please collect your gentleman.",
	"Toasters are now considered safe. Kettles remain under observation.",
	"Lucky washers are still missing all over the city. Finders keepers. We have stopped counting.",
	"A special announcement. Every washer, every job, every corner of Skyharbor. Done. The Authority would like a nap.",
]
