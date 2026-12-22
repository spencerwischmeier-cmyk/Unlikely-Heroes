extends RefCounted
## story30: the mystery builds between the Shift Whistle and the broadcast (final world coordinates). Four small
## beats run by systems/story_beats.gd from the level's `story_beats` (each fires once, when its zone gate is open
## and Vesk comes by, remembered in the save). Level 1 only opens the story: they show that the bots work for
## somebody ("the Foreman") and are taking the city somewhere, and leave every answer for later planets.
##   notice    Dock Plaza (after the plaza fight, before the Freight Gangway's drum chase): fresh work-site notices
##             pasted over the city's own posters (three boards: by the gangway, two on the bridge west to the
##             Market Terrace); Dodger zips over to the gangway board and reads it out. "Signed: the Foreman." / "Foreman of what?" /
##             "Doesn't say. Everything, maybe?"
##   chatter   Market Terrace, tier 2 (after the terrace fight, before the dish is aligned): two crew bots on a
##             break, overheard in beeps and subtitles ("Who's the Foreman?" "Above my pay grade."); they see Vesk,
##             scramble off, and Dodger: "Even the bots don't know who's in charge."
##   haul      Roof Gardens promenade (after the gardens, before the mast climb): the cutscene scene_haul.gd, the
##             work crews carrying Skyharbor north to the Crane Yard ("They're packing it." "Somebody's building
##             something."). With cutscenes off its three lines play in-game.
##   outbound  Crane Yard gate (after the broadcast, before Container Row): the packed-up city on pallets, the tea
##             house sign and the plaza's benches among it, tagged OUTBOUND, TO: OFF-WORLD ("They're shipping
##             Skyharbor off-world. In boxes!" / "So whatever he's building, it isn't here. And it's big."), which
##             sets up the outro's "the signal leads off-world".
## Nothing here names Grudd before the broadcast, shows his face, or hints at who Dodger or Vesk used to be.
## Flags: `--no-story30` (all of it), `--no-beat-notice|chatter|haul|outbound` (one beat and its props),
## `--no-cut-haul` (the haul's lines in-game instead of the cutscene). Stills: `--beat-tour=<dir> --no-bots`.

const Props := preload("res://scripts/cutscene/props.gd")
const Cutscenes := preload("res://scripts/systems/cutscenes.gd")
const P32 := preload("res://scripts/polish32.gd")
const S570 := preload("res://scripts/level/story570/story570.gd")   # story570: these props up close (PC)
const A35 := preload("res://scripts/audio35.gd")   # audio35: the beats' sounds (`--no-audio35`: as before)

## the notice boards: [texture, position, yaw (the face looks along +Z turned by yaw)]
const NOTICES := [
	["res://textures/story30/notice_site.png", Vector3(20.6, 0.0, 35.4), -PI * 0.5],     # plaza, by the Freight Gangway
	["res://textures/story30/notice_chairs.png", Vector3(-33.0, 0.0, 36.55), PI],        # the bridge west, near the plaza end
	["res://textures/story30/notice_shift.png", Vector3(-54.0, 0.0, 29.45), 0.0],         # the bridge west to the Market Terrace
]
## the crew bots' break spot on tier 2, and where they flee to
const CHAT_AT := Vector3(-86.0, 2.4, 17.5)
const CHAT_FLEE := Vector3(-90.5, 2.4, 9.0)
## the OUTBOUND pile against the yard gate's north wall, by the way in to the Container Row conveyor
const PILE_AT := Vector3(-13.0, 0.0, -109.0)
const PILE_YAW := 0.0
## polish32: there a crane gantry leg stood through the middle of it and the Gizmart kiosk hid it from the way in,
## so it stands in the open between the two billboards on the north wall, under the gantry, straight ahead as
## Vesk comes into the yard (`--no-polish32-pile`: the old spot)
const PILE_AT32 := Vector3(0.0, 0.0, -108.9)

static func pile_at() -> Vector3: return PILE_AT32 if P32.on("pile") else PILE_AT

static func args() -> PackedStringArray: return OS.get_cmdline_user_args()
static func on() -> bool: return not args().has("--no-story30")
static func beat_on(id: String) -> bool: return on() and not args().has("--no-beat-" + id)

static func build(L) -> void:
	if not on() or not ("story_beats" in L): return
	Cutscenes.register_scene("haul", "res://scripts/cutscene/scene_haul.gd")
	var beats: Array = L.story_beats
	if beat_on("notice"): beats.append(_notice(L))
	if beat_on("chatter"): beats.append(_chatter(L))
	if beat_on("haul"): beats.append(_haul(L))
	if beat_on("outbound"): beats.append(_outbound(L))

# ---------------------------------------------------------------- notice
static func _notice(L) -> Dictionary:
	for n in NOTICES: _board(L, n[0], n[1], n[2])
	var first: Vector3 = NOTICES[0][1]
	var face := Vector3(sin(NOTICES[0][2]), 0, cos(NOTICES[0][2]))
	# Dodger zips over to the board to read it (so the player looks at it), then back to Vesk's shoulder
	var zip := func() -> float:
		var d: Node = Game.main.get_node_or_null("Dodger") if Game.main else null
		if d and d.has_method("ping_zip"): d.ping_zip(first + face * 1.1 + Vector3(0, 1.5, 0), 8.0)
		A35.notice(first + face * 0.2 + Vector3(0, 1.4, 0))     # the notice rustles on its board
		return 0.6
	return { id = "notice", after = ["plaza"], before = "sp_drum", at = first, r = 15.0,
		talk = [zip,
			["dodger", "'Notice. This harbor is now a work site. Report for your shift.' Signed: the Foreman.", "s30_notice_1"],
			["vesk", "Foreman of what?", "s30_notice_2"],
			["dodger", "Doesn't say. Everything, maybe?", "s30_notice_3"]],
		view = [[first + face * 4.5 + Vector3(0, 0.1, 0), atan2(-face.x, -face.z), -0.05],
			[NOTICES[1][1] + Vector3(sin(NOTICES[1][2]), 0, cos(NOTICES[1][2])) * 4.5 + Vector3(0, 0.1, 0), NOTICES[1][2] + PI, -0.05],
			[NOTICES[2][1] + Vector3(sin(NOTICES[2][2]), 0, cos(NOTICES[2][2])) * 4.5 + Vector3(0, 0.1, 0), NOTICES[2][2] + PI, -0.05]],
		maps = [NOTICES[0][1], NOTICES[1][1], NOTICES[2][1], Vector3(-20.0, 0, 38.0)] }

## a work-site notice board the crews put up: two posts, a backing board, the notice, hazard tape along the foot
static func _board(L, tex: String, pos: Vector3, yaw: float) -> void:
	var n := StaticBody3D.new(); n.name = "S30Notice"; L.add_child(n)
	n.position = pos; n.rotation.y = yaw
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(1.4, 2.2, 0.3); cs.shape = sh
	cs.position = Vector3(0, 1.1, -0.05); n.add_child(cs)
	if S570.ON:
		S570.board(n); Props.picture(n, tex, Vector2(1.06, 1.49), Vector3(0, 1.36, -0.02))
		return
	var post := Props._mat("s30post", Color(0.22, 0.22, 0.24), 0.5, 0.5)
	var ply := Props._mat("s30ply", Color(0.62, 0.5, 0.34), 0.0, 0.85)
	var yel := Props._mat("s30yel", Color(0.95, 0.72, 0.12), 0.1, 0.5)
	for sx in [-0.62, 0.62]: Props.box(n, Vector3(0.09, 2.3, 0.09), post, Vector3(sx, 1.15, -0.08))
	Props.box(n, Vector3(1.36, 1.7, 0.05), ply, Vector3(0, 1.35, -0.06 if OS.get_cmdline_user_args().has("--no-flush521") else -0.058))   # flush521: level with the posts, the two flickered
	Props.box(n, Vector3(1.4, 0.16, 0.12), yel, Vector3(0, 0.3, -0.06))
	Props.box(n, Vector3(1.4, 0.08, 0.14), yel, Vector3(0, 2.26, -0.06))
	Props.picture(n, tex, Vector2(1.06, 1.49), Vector3(0, 1.36, -0.02))

# ---------------------------------------------------------------- chatter
static func _chatter(L) -> Dictionary:
	var bots: Array = []
	var face := Vector3(1, 0, 0)
	for i in 2:
		var b := Node3D.new(); b.name = "S30CrewBot%d" % i; L.add_child(b)
		var body := Node3D.new(); b.add_child(body)
		var path := "res://models/crew_roller.glb" if ResourceLoader.exists("res://models/crew_roller.glb") else "res://models/roller.glb"
		if ResourceLoader.exists(path): body.add_child(load(path).instantiate())
		body.scale = Vector3.ONE * 0.85
		var hat := Props.hard_hat(0.22); hat.position = Vector3(0, 1.1, 0); b.add_child(hat)
		# a lunch box between them
		b.position = CHAT_AT + face * (0.9 if i == 0 else -0.9)
		b.rotation.y = atan2(-face.x, -face.z) if i == 0 else atan2(face.x, face.z)
		bots.append(b)
	var lunch := Node3D.new(); lunch.name = "S30Lunch"; L.add_child(lunch); lunch.position = CHAT_AT
	if S570.ON: S570.lunch(lunch)
	else:
		Props.box(lunch, Vector3(0.36, 0.24, 0.22), Props._mat("s30tin", Color(0.75, 0.2, 0.15), 0.4, 0.4), Vector3(0, 0.12, 0))
		Props.box(lunch, Vector3(0.2, 0.04, 0.04), Props._mat("s30post", Color(0.22, 0.22, 0.24), 0.5, 0.5), Vector3(0, 0.27, 0))
	var beep := func(i: int):
		if is_instance_valid(bots[i]):
			if not A35.crew_beep(i, bots[i].global_position + Vector3(0, 0.8, 0)):
				Snd.at("chars_dodger_happy" if i == 0 else "os_clank", bots[i].global_position + Vector3(0, 0.8, 0), -6, 0.25)
			var t: Tween = bots[i].create_tween(); t.tween_property(bots[i], "position:y", CHAT_AT.y + 0.18, 0.08); t.tween_property(bots[i], "position:y", CHAT_AT.y, 0.12)
	var flee := func() -> float:
		for i in bots.size():
			if not is_instance_valid(bots[i]): continue
			var b: Node3D = bots[i]
			b.look_at(CHAT_FLEE + Vector3(i * 1.2, 0, 0), Vector3.UP, true)
			var t: Tween = b.create_tween()
			t.tween_property(b, "position:y", CHAT_AT.y + 0.5, 0.15)
			t.tween_property(b, "global_position", CHAT_FLEE + Vector3(i * 1.2, 0, 0), 1.0).set_delay(0.1 + i * 0.15)
			t.tween_property(b, "scale", Vector3.ONE * 0.01, 0.25)
			t.tween_callback(b.queue_free)
		if is_instance_valid(lunch):
			var lt: Tween = lunch.create_tween(); lt.tween_interval(0.5); lt.tween_property(lunch, "global_position", CHAT_FLEE, 1.0)
			lt.tween_property(lunch, "scale", Vector3.ONE * 0.01, 0.25); lt.tween_callback(lunch.queue_free)
		if not A35.scramble(CHAT_AT + Vector3(0, 0.6, 0)): Snd.at("roller_fuse", CHAT_AT, -10)
		return 1.4
	var gone := func():
		for b in bots: if is_instance_valid(b): b.queue_free()
		if is_instance_valid(lunch): lunch.queue_free()
	# a save that already had the beat: the bots have long finished their break
	if _seen("chatter"): gone.call()
	return { id = "chatter", after = ["turbines", "terrace"], before = "mast", at = CHAT_AT, r = 11.0,
		talk = [["crew bot", "Shift two starts at the mast. Big broadcast.", "", beep.bind(0)],
			["crew bot", "Who's broadcasting?", "", beep.bind(1)],
			["crew bot", "The Foreman.", "", beep.bind(0)],
			["crew bot", "Who's the Foreman?", "", beep.bind(1)],
			["crew bot", "...Above my pay grade.", "", beep.bind(0)],
			["crew bot", "Uh oh. Break's over!", "", beep.bind(1)],
			flee,
			["dodger", "Huh. Even the bots don't know who's in charge.", "s30_chat_1"]],
		gap = 0.45, stale = gone,
		view = [[Vector3(-80.5, 2.5, 20.5), atan2(-5.5, -3.0), -0.12]] }

static func _seen(id: String) -> bool:
	return Game.data != null and Game.data.get("collected") is Dictionary and Game.data.collected.has("beat:" + id)

# ---------------------------------------------------------------- haul (the cutscene)
static func _haul(L) -> Dictionary:
	var pr: Rect2 = L.islands.get("promenade", Rect2(-56, -40, 6, 26))
	var y: float = L.heights.get("promenade", 8.8)
	var at := Vector3(pr.get_center().x, y, pr.position.y + pr.size.y * 0.4)
	return { id = "haul", after = ["gardens"], before = "mast_climb", at = at, r = 6.0, cut = "haul",
		talk = [["dodger", "Vesk. They're not wrecking the city. They're packing it.", "s30_haul_1"],
			["vesk", "Nobody takes a city apart for fun. Somebody's building something.", "s30_haul_2"],
			["dodger", "With OUR benches?", "s30_haul_3"]],
		view = [[at + Vector3(-1.5, 0.1, 0), PI * 0.5, -0.15]] }

# ---------------------------------------------------------------- outbound
static func _outbound(L) -> Dictionary:
	var n := StaticBody3D.new(); n.name = "S30Outbound"; L.add_child(n)
	var pile := pile_at()
	n.position = pile; n.rotation.y = PILE_YAW
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(5.2, 1.6, 2.4); cs.shape = sh
	cs.position = Vector3(0, 0.8, 0); n.add_child(cs)
	if S570.ON:
		S570.pile(n)
		Props.picture(n, "res://textures/story30/tea_sign.png", Vector2(1.5, 0.75), Vector3(1.4, 0.393, 1.04), Vector3(-0.18, 0, 0))
	else:
		var pallet := Props._mat("s30pallet", Color(0.6, 0.46, 0.28), 0.0, 0.9)
		var wrap := Props._mat("s30wrap", Color(0.85, 0.88, 0.9), 0.0, 0.3)
		var strap := Props._mat("s30strap", Color(0.9, 0.5, 0.12), 0.0, 0.6)
		for i in 2:
			var px := -1.3 + i * 2.6
			Props.box(n, Vector3(2.4, 0.16, 2.2), pallet, Vector3(px, 0.08, 0))
			for k in 2: Props.box(n, Vector3(0.06, 1.4, 2.24), strap, Vector3(px - 0.5 + k, 0.86, 0))
		# left pallet: two benches stacked and strapped, a street clock lying on top
		var b1 := Props.city_piece("bench"); b1.position = Vector3(-1.3, 0.16, 0.25); n.add_child(b1)
		var b2 := Props.city_piece("bench"); b2.position = Vector3(-1.3, 0.62, -0.25); b2.rotation.y = PI; n.add_child(b2)
		var ck := Props.city_piece("clock"); ck.position = Vector3(-0.3, 1.25, 0.0); ck.rotation = Vector3(0, 0, PI / 2); n.add_child(ck)
		# right pallet: lamp posts in a bundle, the Rusty Kettle's sign leaning on them, a wrapped planter
		for k in 3:
			var lp := Props.city_piece("lamp"); lp.position = Vector3(0.0, 0.3 + k * 0.2, -0.5 + k * 0.25); lp.rotation = Vector3(0, 0, -PI / 2)
			n.add_child(lp)
		var sg := Props.city_piece("sign"); sg.position = Vector3(1.4, -0.05, 1.12); sg.rotation = Vector3(-0.18, 0, 0); n.add_child(sg)
		var pl := Props.city_piece("planter"); pl.position = Vector3(1.9, 0.16, -0.45); n.add_child(pl)
		Props.box(n, Vector3(1.0, 1.2, 1.0), wrap, Vector3(1.9, 0.76, -0.45))
	# shipping tags
	Props.picture(n, "res://textures/story30/outbound_tag.png", Vector2(0.8, 0.5), Vector3(-1.3, 0.95, 1.14))
	Props.picture(n, "res://textures/story30/outbound_tag.png", Vector2(0.8, 0.5), Vector3(1.9, 1.0, 0.07))
	var face := Vector3(sin(PILE_YAW), 0, cos(PILE_YAW))
	var view: Array = [[Vector3(3.0, 0.1, -101.0), atan2(-3.0, -8.4), -0.1]] if P32.on("pile") else [[Vector3(-4.0, 0.1, -105.5), atan2(-9.0, -3.5), -0.1]]
	return { id = "outbound", after = ["mast"], before = "yard_row", at = pile + face * 1.5, r = 9.0,
		start = func(): A35.outbound(pile + Vector3(0, 0.8, 0)),
		talk = [["dodger", "Hey! The Rusty Kettle's sign. And the plaza benches! They're shipping Skyharbor off-world. In boxes!", "s30_out_1"],
			["vesk", "So whatever he's building, it isn't here. And it's big.", "s30_out_2"]],
		view = view, maps = [pile] }
