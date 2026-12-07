extends "res://scripts/level/life70/life70.gd"
## life102 (2026-12-07, priority 2 "the world comes to life"): cheap life for the quietest spots found in the audit.
##   Scrapline Halt + tram viaduct (the first walk out of the Junkyard, only fire and smoke moved): a lost-luggage porter bot
##     hauling bags along the platform, pigeons on the shelter and gantry.
##   Junkyard once the first fight is won (nothing changed after it): the yard folk step out from the heaps and gate,
##     and a few stranded commuters gather on the Halt platform, chatting (they cheer when Vesk passes via life77).
##   Crane Yard arena once the Crane Bot is scrapped (nothing changed after the boss): dock workers walk in to look.
## Everything is scenery without bodies (nothing can block a route or a fight) and sleeps when Vesk is far away; it
## builds on life48/life70's spot picking, models and cowering. Phones get fewer bits (Device.scale).
## Flags: --no-life102 (all), --life102-litter (opt-in scraps), --life102-test (headless check), --life102-log (placement).

const Litter := preload("res://scripts/level/life102/life102_litter.gd")

static func on102() -> bool: return not OS.get_cmdline_user_args().has("--no-life102")

# final coordinates 
const HALT := Rect2(-15, 93, 30, 20)
const VIADUCT := Rect2(-4, 46, 8, 47)
const GATE_YARD := Rect2(-12, 140, 24, 14)
const ARENA := Rect2(10, -112, 40, 34)

var litter: Node3D

func _ready() -> void:
	super()
	rng.seed = 10202
	log_on = OS.get_cmdline_user_args().has("--life102-log") or log_on

func _plan() -> void:
	if _flag("--no-life102-bots"):
		jobs.append(func(): _haul(HALT, 0.0, 9.0, "bot", Color(0.85, 0.95, 1.0)))
	if _flag("--no-life102-birds"):
		for i in Device.scale(3, 1): jobs.append(func(): _bird(HALT, 0.0, 2.2, 3.4))     # shelter roof, sign posts, gantry
		for i in Device.scale(2, 1): jobs.append(func(): _bird(VIADUCT, 0.0, 0.6, 7.0))   # cable masts and rails on the viaduct
	if _flag("--no-life102-people"):
		# once the Junkyard fight is won
		jobs.append(func(): _crew(["goat", "mole"], HALT, 0.0, "junkyard", 1))
		jobs.append(func(): _crew(["frog", "bird"], GATE_YARD, 0.0, "junkyard", 3))
		jobs.append(func(): _crew(["mole", "frog"], Rect2(-44, 116, 18, 28), 0.0, "junkyard", 2))
		# once the Crane Bot is scrapped
		jobs.append(func(): _crew(["goat", "frog"], ARENA, 0.0, "yard", 0))
		jobs.append(func(): _crew(["bird", "mole"], ARENA, 0.0, "yard", 2))
	if not _flag("--life102-litter"):   # opt-in only: Spencer wants no new scenery, so the scraps are off by default
		litter = Litter.new(); litter.name = "Litter"
		add_child(litter)
		litter.setup([[HALT, Vector3(0, 0, -1)], [VIADUCT, Vector3(0, 0, -1)]], Device.scale(14, 6))

func _process(dt: float) -> void:
	super(dt)
	pass
