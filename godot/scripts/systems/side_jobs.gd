extends Node
## Side jobs: optional challenges (four in level 1, five in the catalogue) that make wandering off the story path worth it. The layout (where each
## lives) comes from scripts/level/areas/w_side_jobs.gd through the level's "side_jobs" meta; this node builds
## the moving parts, runs them, draws a small HUD card while one is on, pays out and saves.
##   sprint   SCRAPLINE SPRINT  stand on the pad at Scrapline Halt: 3-2-1-GO, up the ramp, down the overhead cable
##                              through six ring gates to the plaza. Under PAR clears it, under GOLD wins a washer.
##   cams     SNOOP CAMS        Mabbet the stallkeeper (plaza, south edge) wants Grudd's six spy cameras gone: on
##                              roofs, a bridge arch, a gangway truss and poles. Smash (or shoot) them all. Each
##                              camera stays smashed in the save.
##   courier  BEAT THE COURIER  stand on the pad on the Roof Gardens promenade and race a Grudd Express parcel
##                              drone over the two hooks and down the cableway to the Mast terminal.
##   gallery  POP-UP GALLERY    stand on the pad at the Berth: twelve cardboard foremen pop up for two seconds each.
##                              8 hits clears it, all 12 wins the washer.
##   stamps   STAMP SLAM        five press stamps in the Sorting Works: air-slam each one. The clock starts on the
##                              first; all five inside PAR clears it, inside GOLD wins the washer.
## gal191: the gallery is switched OFF in level 1 (rosters/skyharbor.gd SIDE_JOBS; `--no-gal191` brings it back): four jobs
## are left and every list and count (menu rows, SIDE JOBS x/4, washers) skips it. Its code stays for a later level.
## A run never starts while a story fight, a cutscene or a menu is up, and a running one is called off if one
## starts, if Vesk falls off the world or wanders far from the course. Step back on the pad to try again.
## Saved in Game.data.side_jobs = { id: { done, gold, best } } (+ "cams_hit": [index...]). The pause menu's
## MOVES & BOT FILE page has a SIDE JOBS tab (rows()). First clear pays sprockets, the gold run a Lucky Washer
## (spots "job_<id>" in the level's pickup list, never placed in the world).
## Flags: `--no-challenges` (no jobs at all; w_side_jobs.gd builds nothing either), `--jobs-log` prints what
## happens, `--challenge-test[=sprint,cams,...]` drives each job headless with real input where it can and
## prints PASS/FAIL per job, then quits (use with --no-title --no-bots --no-cutscenes). `--jobs-shot=<id>|menu`
## stages a job (or opens the SIDE JOBS page) for a screenshot with --shot.
## Sound (art/sfx_new_features.py, art/voice_new_features.py; `--no-new-sfx` puts back the old placeholders and
## subtitle-only lines): countdown beeps and a GO, a chime per ring gate, finish / gold / fail stingers, spy cam
## smashes, pop-up flips and cardboard whacks, a press-stamp slam, the courier drone's rotor loop (louder and
## higher while it races). The first-time lines are voiced, and Mabbet (an original designed voice) cheers each
## smashed camera, nags while some are left and waves you off once they're all gone.

const P500 := preload("res://scripts/level/pad500/pad500.gd")     # pad500: pad rumble
const HD := preload("res://scripts/ui/hud_draw.gd")
const A497 := preload("res://scripts/level/a11y497/a11y497.gd")   # a11y497: LARGE text grows this too
const J251 := preload("res://scripts/level/jobs251/jobs251.gd")   # jobs251: no start while a fight is on around Vesk
const J496 := preload("res://scripts/level/jobs496/jobs496.gd")   # jobs496: free roam (`--no-jobs496`)
const J498 := preload("res://scripts/level/jobs498/jobs498.gd")   # jobs498: apart from the City Runs (`--no-jobs498`)
const J497 := preload("res://scripts/level/jobs497/jobs497.gd")   # jobs497: the card at every text size, fair endings (`--no-jobs497`)
const J495 := preload("res://scripts/level/jobs495/jobs495.gd")   # jobs495: clearer cards, pace, splits, courier rematch (`--no-jobs495`)
const O958 := preload("res://scripts/level/o958/o958.gd")   # o958: the card's still parts are kept (`--no-o958`)
const GOLD := Color(1.0, 0.82, 0.3)
const CYAN := Color(0.45, 0.95, 1.0)
const GREEN := Color(0.55, 1.0, 0.55)
const RED := Color(1.0, 0.4, 0.3)
const COUNT_T := 3.0
const PAD_R := 1.4

## the list, in menu order. kind "time": lower is better (par/gold in seconds); "score": higher is better;
## "count": do them all. nuts: sprocket pickups on the first clear (x10 sprockets each).
const JOBS := [
	{ id = "sprint", name = "SCRAPLINE SPRINT", where = "Scrapline Halt", kind = "time", par = 7.5, gold = 5.5, nuts = 6, icon = "dash",
		goal = "Up the ramp and down the cable through every gate. Dash on the cable!" },
	{ id = "cams", name = "SNOOP CAMS", where = "Dock Plaza", kind = "count", total = 6, nuts = 10, icon = "boss",
		goal = "Smash Foreman Grudd's six spy cameras around the plaza and its bridges." },
	{ id = "courier", name = "BEAT THE COURIER", where = "Roof Gardens", kind = "time", par = 7.0, gold = 5.0, nuts = 10, icon = "flag",
		goal = "Race the parcel drone over the hooks and down the cableway to the Mast." },
	{ id = "gallery", name = "POP-UP GALLERY", where = "The Berth", kind = "score", total = 12, par = 8, gold = 12, nuts = 8, icon = "bolt",
		goal = "Twelve cardboard foremen pop up. Whack or shoot 8 to clear, all 12 for gold." },
	{ id = "stamps", name = "STAMP SLAM", where = "Sorting Works", kind = "time", par = 30.0, gold = 15.0, nuts = 7, icon = "hull",
		goal = "Air-slam all five press stamps before the shift horn." },
]
## gal191: JOBS is the whole catalogue; the level's rosters/<level>.gd `SIDE_JOBS := { off = [ids] }` leaves some out
## (Skyharbor: the gallery). `--no-gal191` puts them all back. Use active() / enabled(), not JOBS, for what a level has.
static func enabled(id: String) -> bool:
	var args := OS.get_cmdline_user_args()
	if args.has("--no-gal191"): return true
	var lv: String = String(Game.data.get("level", "")) if Game.data else ""
	var path := "res://scripts/level/rosters/" + lv + ".gd"
	if lv == "" or not ResourceLoader.exists(path): return true
	var sj = (load(path) as Script).get_script_constant_map().get("SIDE_JOBS", {})
	return not (sj is Dictionary and (sj.get("off", []) as Array).has(id))

static func active() -> Array:
	return JOBS.filter(func(j): return enabled(j.id))

## the voiced takes of LINES (art/voice_new_features.py)
const LINE_VOICE := {sprint = "dodger_jobSprint_1", cams = "mabbet_cams_1", courier = "courier_hello_1",
	gallery = "dodger_jobGallery_1", stamps = "vesk_jobStamps_1"}
const LINES := {
	sprint = ["dodger", "A starter's pad! Hop on and we race the overhead cable to the plaza. Dash on the line to go faster!"],
	cams = ["mabbet", "Oi, big fella! Grudd's bolted snoop-cams all over my plaza. Six of 'em! Smash the lot and I'll make it worth your while."],
	courier = ["courier", "GRUDD EXPRESS. PARCEL FOR THE SIGNAL MAST. NOBODY BEATS GRUDD EXPRESS. STEP ON THE PAD IF YOU DISAGREE."],
	gallery = ["dodger", "A pop-up gallery! Cardboard Grudds. Stand on the pad and knock 'em flat before they duck."],
	stamps = ["vesk", "Press stamps. Bet they'd go off with a proper slam from up high. Five of 'em, before the horn."],
}

var off := false
var log_on := OS.get_cmdline_user_args().has("--jobs-log")
var lay: Dictionary = {}
var root: Node3D
var pads := {}          # id -> { pos, node, token, armed }
var rings: Array = []   # sprint ring nodes
var cams: Array = []    # SpyCam nodes
var popups: Array = []  # Popup nodes
var plates: Array = []  # { node, pos, lit, top: MeshInstance3D }
var drone: Node3D
var drone_rotors: Array = []
const J500 := preload("res://scripts/level/jobs500/jobs500.gd")   # jobs500: Mabbet, the snoop cams and the drone up close (`--no-jobs500`)
var npc: Node3D
var npc_ap: AnimationPlayer
var npc_anim := ""
var npc_near := false
var npc_near_at := 0.0  # l795: (t) when Vesk came up to her
var npc_cd := 8.0       # (t) no Mabbet chatter before this
var run := {}           # the running job: id, phase ("count" | "go"), t, ...
var result := {}        # the card after a run: title, sub, col, t
var mats := {}
var t := 0.0
var near_t := 0.0
var ui: CanvasLayer
var card: Control
var head: Font
var body: Font
var quiet := false      # traversal / story / enemy tests: pads never start a run (the props stay)
# --challenge-test
var test_on := false
var test_ids: Array = []
var auto := {}          # autopilot: { steps, i, t, aim: Array, ai, dash_rail }

static func record(id: String) -> Dictionary:
	var d = Game.data.get("side_jobs", {})
	if not (d is Dictionary): return {}
	var r = d.get(id, {})
	return r if r is Dictionary else {}

static func _set_record(id: String, r: Dictionary) -> void:
	var d = Game.data.get("side_jobs", {})
	if not (d is Dictionary): d = {}
	d[id] = r; Game.data["side_jobs"] = d

static func job(id: String) -> Dictionary:
	for j in JOBS: if j.id == id: return j
	return {}

static func fmt_time(s: float) -> String:
	return "%d:%05.2f" % [int(s) / 60, fmod(s, 60.0)]

## For the pause menu: one row per job. [] with --no-challenges.
static func rows() -> Array:
	if OS.get_cmdline_user_args().has("--no-challenges"): return []
	var out := []
	for j in active():
		var r := record(j.id)
		var best := ""
		var target := ""
		match j.kind:
			"time":
				if r.has("best"): best = "BEST " + fmt_time(float(r.best))
				target = "PAR %s   GOLD %s" % [fmt_time(j.par), fmt_time(j.gold)]
				if j.id == "courier": target = "BEAT THE DRONE   GOLD BY 2 S"
			"score":
				if r.has("best"): best = "BEST %d/%d" % [int(r.best), j.total]
				target = "CLEAR %d   GOLD %d" % [j.par, j.gold]
			"count":
				best = "%d/%d SMASHED" % [_cams_hit().size(), j.total]
				target = "ALL %d" % j.total
		out.append({ id = j.id, name = j.name, where = j.where, goal = j.goal, icon = j.icon, done = bool(r.get("done", false)),
			gold = bool(r.get("gold", false)), best = best, target = target })
	return out

static func done_count() -> Vector2i:
	var n := 0
	var act := active()
	for j in act: if record(j.id).get("done", false): n += 1   # a gallery record in an old save is never counted
	return Vector2i(n, act.size())

# ---------------------------------------------------------------- setup
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	off = args.has("--no-challenges") or Game.level == null or not Game.level.has_meta("side_jobs")
	if off: set_physics_process(false); set_process(false); return
	for a in args:
		if a.begins_with("--traverse") or a.begins_with("--enemy-test") or (a == "--story-auto" and not OS.get_cmdline_user_args().has("--teach-pace")) or a.begins_with("--skirmish-test"): quiet = true
		if a.begins_with("--challenge-test"):
			test_on = true
			test_ids = Array(a.substr(17).split(",", false)) if a.length() > 17 else ["sprint_easy", "abort", "gallery_off"] + active().map(func(j): return j.id)
	process_physics_priority = -50     # the autopilot presses keys before Vesk reads them
	lay = Game.level.get_meta("side_jobs")
	head = HD.head_font(); body = HD.body_font()
	_mats()
	root = Node3D.new(); root.name = "SideJobs"; Game.level.add_child(root)
	ui = CanvasLayer.new(); ui.layer = 5; add_child(ui)
	card = Control.new(); card.set_anchors_preset(Control.PRESET_FULL_RECT); card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.draw.connect(_draw_card); ui.add_child(card)
	Game.player_fell.connect(func(): _abort("FELL OFF THE COURSE"))
	Game.player_downed.connect(func(): _abort("KNOCKED OUT"))
	Game.cutscene_started.connect(func(_id): _abort(""))
	Game.player_respawned.connect(func(_p): _abort("BACK AT THE CHECKPOINT"))    # pause menu > Restart from checkpoint
	Game.slam_landed.connect(_on_slam)
	_build.call_deferred()
	if test_on: _test.call_deferred()
	for a in args: if a.begins_with("--jobs-shot="): _shot.call_deferred(a.substr(12))

func _mats() -> void:
	mats.pad = M_glow(GOLD, 2.5)
	mats.pad_done = preload("res://scripts/level/cvd272/cvd272.gd").pad_done(M_glow(GREEN, 2.0))   # cvd272: done pad reads dim
	mats.ring = M_glow(GOLD, 3.0)
	mats.ring_dim = M_glow(CYAN, 1.2)
	mats.dark = _std(Color(0.16, 0.18, 0.22), 0.7, 0.4)
	mats.grey = _std(Color(0.42, 0.45, 0.5), 0.8, 0.35)
	mats.orange = _std(Color(0.95, 0.45, 0.12), 0.3, 0.5)
	mats.yellow = _std(Color(0.95, 0.75, 0.15), 0.2, 0.5)
	mats.card = _std(Color(0.72, 0.56, 0.36), 0.0, 0.9)
	mats.skin = _std(Color(0.86, 0.62, 0.45), 0.0, 0.8)
	mats.overall = _std(Color(0.85, 0.35, 0.12), 0.0, 0.8)
	mats.white = _std(Color(0.95, 0.95, 0.92), 0.0, 0.7)
	mats.red = M_glow(Color(1, 0.12, 0.08), 4.0)
	mats.lens = _std(Color(0.05, 0.07, 0.1), 0.9, 0.1)
	mats.parcel = _std(Color(0.62, 0.45, 0.28), 0.0, 0.9)
	mats.hazard = _std(Color(0.1, 0.1, 0.1), 0.3, 0.6)
	mats.green = M_glow(GREEN, 3.0)

static func M_glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e
	return m

static func _std(c: Color, metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.metallic = metal; m.roughness = rough
	return m

func _mesh(m: Mesh, mat: Material, pos: Vector3, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat; mi.position = pos; parent.add_child(mi)
	return mi

func _boxm(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new(); b.size = size; return b

func _cylm(rt: float, rb: float, h: float, seg := 16) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = rt; c.bottom_radius = rb; c.height = h; c.radial_segments = seg; c.rings = 1; return c

func _floor_at(p: Vector3, from_h := 30.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, from_h, 0), p - Vector3(0, 20, 0)); q.collision_mask = 1
	var h := Game.main.get_world_3d().direct_space_state.intersect_ray(q)
	return h.position.y if h else p.y

func _build() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	for id in ["sprint", "courier", "gallery"]: if enabled(id): _pad(id, lay[id].pad)
	_build_rings()
	_build_cams()
	_build_npc()
	_build_drone()
	if enabled("gallery"): _build_gallery()
	_build_stamps()
	if log_on: print("[jobs] built: %d rings, %d cams, %d pop-ups, %d stamps" % [rings.size(), cams.size(), popups.size(), plates.size()])

func _pad(id: String, pos: Vector3) -> void:
	var n := Node3D.new(); root.add_child(n); n.global_position = pos
	var face := _mesh(_cylm(1.2, 1.2, 0.04, 32), mats.pad_done if record(id).get("done", false) else mats.pad, Vector3(0, 0.12, 0), n)
	var tok := Node3D.new(); tok.position = Vector3(0, 2.3, 0); n.add_child(tok)
	var tm := TorusMesh.new(); tm.inner_radius = 0.34; tm.outer_radius = 0.46; tm.rings = 24; tm.ring_segments = 8
	var tr := _mesh(tm, mats.ring, Vector3.ZERO, tok); tr.rotation.x = PI / 2
	_mesh(_boxm(Vector3(0.06, 0.3, 0.06)), mats.white, Vector3(0, 0.13, 0), tok)
	_mesh(_boxm(Vector3(0.2, 0.06, 0.06)), mats.white, Vector3(0.08, 0, 0), tok)
	_mesh(_cylm(0.08, 0.08, 0.12, 8), mats.ring, Vector3(0, 0.55, 0), tok)
	var l := OmniLight3D.new(); l.light_color = GOLD; l.light_energy = 1.4; l.omni_range = 4.0; l.position.y = 1.2; n.add_child(l)
	pads[id] = { pos = pos, node = n, token = tok, face = face, armed = true }

# ---------------------------------------------------------------- build: rings (sprint)
func _build_rings() -> void:
	var rs: Array = lay.sprint.rings
	for i in rs.size():
		var r: Dictionary = rs[i]
		var nxt: Vector3 = rs[mini(i + 1, rs.size() - 1)].pos
		var prv: Vector3 = rs[maxi(i - 1, 0)].pos
		var dir: Vector3 = (nxt - prv)
		dir.y = 0.0
		if dir.length() < 0.1: dir = Vector3(0, 0, -1)
		var n := Node3D.new(); root.add_child(n); n.global_position = r.pos
		n.look_at(r.pos + dir.normalized(), Vector3.UP)
		var tm := TorusMesh.new(); tm.inner_radius = float(r.r) * 0.86; tm.outer_radius = float(r.r); tm.rings = 32; tm.ring_segments = 8
		var mi := _mesh(tm, mats.ring_dim, Vector3.ZERO, n); mi.rotation.x = PI / 2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		rings.append(n)

# ---------------------------------------------------------------- build: snoop cams
class SpyCam extends Node3D:
	var dead := false
	var index := 0
	var owner_sys: Node
	var head_n: Node3D
	var phase := 0.0
	func center() -> Vector3:
		return global_position + Vector3(0, 0.35, 0)
	func damage(_a: float, p: Vector3, d: Vector3) -> bool:
		if dead: return false
		dead = true
		remove_from_group("targets")
		for c in find_children("*", "StaticBody3D", true, false): (c as StaticBody3D).collision_layer = 0
		FX.hit_sparks(p, d, Color(1, 0.6, 0.3), 14)
		FX.explosion(center(), 0.35)
		Snd.at(Snd.alt("job_cam_smash", "chars_bot_break"), center(), -1, 0.1, 0.05)
		if Game.combat: Game.combat.drop_nuts(center(), 2)
		var tw := head_n.create_tween()
		tw.tween_property(head_n, "rotation", Vector3(1.2, head_n.rotation.y + 2.0, 0.6), 0.4).set_trans(Tween.TRANS_BACK)
		tw.parallel().tween_property(head_n, "position:y", head_n.position.y - 0.25, 0.4)
		owner_sys._cam_smashed(self)
		return true

func _build_cams() -> void:
	var hit: Array = _cams_hit()
	var i := 0
	for c in lay.cams.cams:
		var base: Vector3 = c.pos
		var h := float(c.get("h", 0.0))
		if c.get("drop", false): base.y = _floor_at(c.pos)
		elif h > 0.0: base.y = _floor_at(c.pos, 3.0)
		var cam := SpyCam.new(); cam.index = i; cam.owner_sys = self; cam.phase = i * 1.7
		root.add_child(cam); cam.global_position = base + Vector3(0, h, 0)
		var hd := Node3D.new(); hd.position = Vector3(0, 0.38, 0); cam.add_child(hd); cam.head_n = hd
		if not J500.cam(self, cam, hd, h): _plain_cam(cam, hd, h)   # jobs500
		var sb := StaticBody3D.new(); sb.collision_layer = 4; sb.collision_mask = 0; sb.set_meta("owner", cam)
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(0.9, 0.9, 0.9); cs.shape = sh; cs.position.y = 0.35
		sb.add_child(cs); cam.add_child(sb)
		if i in hit:
			cam.dead = true; sb.collision_layer = 0; hd.rotation = Vector3(1.2, 2.0, 0.6); hd.position.y -= 0.25
		else:
			cam.add_to_group("targets"); cam.add_to_group("switches"); cam.add_to_group("ping_reveal"); cam.set_meta("ping_icon", "boss")
		cams.append(cam)
		i += 1

func _plain_cam(cam: Node3D, hd: Node3D, h: float) -> void:
	if h > 0.0: _mesh(_cylm(0.06, 0.08, h, 8), mats.dark, Vector3(0, -h / 2, 0), cam)
	_mesh(_boxm(Vector3(0.4, 0.12, 0.4)), mats.dark, Vector3(0, 0.06, 0), cam)
	_mesh(_cylm(0.05, 0.05, 0.26, 6), mats.grey, Vector3(0, -0.16, 0), hd)
	_mesh(_boxm(Vector3(0.36, 0.32, 0.6)), mats.orange, Vector3.ZERO, hd)
	_mesh(_boxm(Vector3(0.4, 0.06, 0.66)), mats.dark, Vector3(0, 0.19, -0.02), hd)
	var lens := _mesh(_cylm(0.12, 0.14, 0.14, 12), mats.lens, Vector3(0, 0, 0.36), hd); lens.rotation.x = PI / 2
	var led := _mesh(SphereMesh.new(), mats.red, Vector3(0.12, 0.12, 0.31), hd); led.scale = Vector3.ONE * 0.08

## Continue / New Game (menus.gd): the cams were built before the save was read; match them to it now.
func reload_from_save() -> void:
	if off: return
	if not run.is_empty(): _abort("")
	var hit: Array = _cams_hit()
	for cam in cams:
		var sb: StaticBody3D = cam.find_children("*", "StaticBody3D", true, false)[0]
		var want: bool = cam.index in hit
		if want == cam.dead: continue
		cam.dead = want
		var hd: Node3D = cam.head_n
		if want:
			sb.collision_layer = 0; hd.rotation = Vector3(1.2, 2.0, 0.6); hd.position.y = 0.38 - 0.25
			for g in ["targets", "switches", "ping_reveal"]: cam.remove_from_group(g)
		else:
			sb.collision_layer = 4; hd.rotation = Vector3.ZERO; hd.position.y = 0.38
			for g in ["targets", "switches", "ping_reveal"]: cam.add_to_group(g)
			cam.set_meta("ping_icon", "boss")

static func _cams_hit() -> Array:
	var d = Game.data.get("side_jobs", {})
	var h = d.get("cams_hit", []) if d is Dictionary else []
	var out: Array = []
	if h is Array:      # a save read back from JSON holds floats (0.0 is not `in` [0]): whole numbers, once each
		for x in h: if not int(x) in out: out.append(int(x))
	return out

func _cam_smashed(cam: SpyCam) -> void:
	var hit := _cams_hit().duplicate()
	if not (cam.index in hit): hit.append(cam.index)
	var d = Game.data.get("side_jobs", {})
	if not (d is Dictionary): d = {}
	d["cams_hit"] = hit; Game.data["side_jobs"] = d
	var total: int = cams.size()
	if log_on: print("[jobs] cam %d smashed (%d/%d)" % [cam.index, hit.size(), total])
	if hit.size() >= total and not record("cams").get("done", false):
		_set_record("cams", { done = true, gold = true, best = hit.size() })
		_say("mabbet", "That's the lot! Grudd's blind as a brick now. Here, take these, and this lucky washer I found in the till.", "mabbet_camsDone_1")
		_pay("cams", true, true)
		_result("SNOOP CAMS: DONE!", "All six cameras smashed", GREEN)
		_npc_play("hop")
	else:
		if Game.hud and Game.hud.has_method("toast_small"): Game.hud.toast_small(J495.cam_toast("SNOOP CAM  %d/%d" % [hit.size(), total], hit, total), GOLD)
		Snd.play("combo_up", -6, 0.0, 0.0)
		# Mabbet cheers from her stall when she can see it (Vesk not too far from her)
		if npc and not quiet and Game.player and Game.player.global_position.distance_to(npc.global_position) < 40.0:
			Snd.bark("mabbet", "smash", 0.7)
	Game.save()

func _build_npc() -> void:
	var p: Vector3 = lay.cams.npc
	p.y = _floor_at(p, 2.0)
	npc = Node3D.new(); npc.name = "Mabbet"; root.add_child(npc); npc.global_position = p; npc.rotation.y = lay.cams.npc_yaw
	var path := "res://models/citizens/cit_mole.glb"
	if ResourceLoader.exists(path):
		var m: Node3D = (load(path) as PackedScene).instantiate(); npc.add_child(m)
		npc_ap = m.find_child("AnimationPlayer", true, false)
		if npc_ap:
			preload("res://scripts/level/o776/o776.gd").mine(npc_ap, npc)      # o776: rests off screen
			for a in npc_ap.get_animation_list(): npc_ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		# her shop apron, so she reads as someone in particular (jobs500: the one on her own model, not this box)
		if J500.apron(): _mesh(_boxm(Vector3(0.5, 0.5, 0.05)), mats.yellow, Vector3(0, 0.75, 0.26), npc)
	else:
		_mesh(CapsuleMesh.new(), mats.overall, Vector3(0, 0.9, 0), npc)
	_npc_play("idle")

func _npc_play(clip: String) -> void:
	if npc_ap == null or npc_anim == clip: return
	npc_anim = clip
	var c := clip if npc_ap.has_animation(clip) else "idle"
	if npc_ap.has_animation(c): npc_ap.play(c, 0.3)

# ---------------------------------------------------------------- build: courier drone
func _build_drone() -> void:
	drone = Node3D.new(); drone.name = "CourierDrone"; root.add_child(drone)
	drone.global_position = lay.courier.path[0]
	drone_rotors = J500.drone(self, drone)   # jobs500
	if drone_rotors.is_empty(): _plain_drone()
	drone.add_to_group("ping_reveal")
	drone.set_meta("ping_icon", "flag")
	_drone_snd(false)

func _plain_drone() -> void:
	_mesh(_boxm(Vector3(0.9, 0.34, 0.7)), mats.orange, Vector3.ZERO, drone)
	_mesh(_boxm(Vector3(0.94, 0.1, 0.74)), mats.dark, Vector3(0, 0.2, 0), drone)
	_mesh(_boxm(Vector3(0.6, 0.5, 0.5)), mats.parcel, Vector3(0, -0.5, 0), drone)
	_mesh(_boxm(Vector3(0.62, 0.06, 0.08)), mats.white, Vector3(0, -0.5, 0), drone)   # parcel tape
	_mesh(_boxm(Vector3(0.05, 0.3, 0.05)), mats.dark, Vector3(0, -0.2, 0), drone)
	for s in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var arm := _mesh(_boxm(Vector3(0.08, 0.06, 0.6)), mats.dark, Vector3(s.x * 0.38, 0.1, s.y * 0.3), drone)
		arm.rotation.y = s.x * s.y * 0.8
		var rot := Node3D.new(); rot.position = Vector3(s.x * 0.6, 0.2, s.y * 0.5); drone.add_child(rot)
		_mesh(_cylm(0.06, 0.06, 0.1, 8), mats.grey, Vector3.ZERO, rot)
		_mesh(_boxm(Vector3(0.62, 0.02, 0.08)), mats.grey, Vector3(0, 0.06, 0), rot)
		drone_rotors.append(rot)
	var lamp := _mesh(SphereMesh.new(), mats.red, Vector3(0, 0.05, 0.37), drone); lamp.scale = Vector3.ONE * 0.12

func _drone_at(dist: float) -> Vector3:
	var pts: Array = lay.courier.path
	for i in pts.size() - 1:
		var seg: float = (pts[i + 1] - pts[i]).length()
		if dist <= seg: return (pts[i] as Vector3).lerp(pts[i + 1], dist / seg)
		dist -= seg
	return pts[pts.size() - 1]

func _path_len() -> float:
	var pts: Array = lay.courier.path
	var l := 0.0
	for i in pts.size() - 1: l += (pts[i + 1] - pts[i]).length()
	return l

# ---------------------------------------------------------------- build: pop-up gallery
class PopCard extends Node3D:
	var dead := true         # only a target while it is up
	var up := 0.0            # 0 down (flat), 1 upright
	var want := 0.0
	var hold := 0.0
	var hinge: Node3D
	var body: StaticBody3D
	var owner_sys: Node
	func center() -> Vector3:
		return global_position + Vector3(0, 1.0, 0)
	func raise(time: float) -> void:
		want = 1.0; hold = time; dead = false
		add_to_group("targets"); add_to_group("switches"); body.collision_layer = 4
		Snd.at(Snd.alt("job_popup", "os_creak"), global_position, -6 if not Snd.has_sound("job_popup") else -2, 0.15, 0.0)
	func drop() -> void:
		want = 0.0; hold = 0.0
		if not dead:
			dead = true; remove_from_group("targets"); body.collision_layer = 0
	func damage(_a: float, p: Vector3, d: Vector3) -> bool:
		if dead or up < 0.5: return false
		drop()
		FX.hit_sparks(p, d, Color(1, 0.85, 0.5), 10)
		Snd.at(Snd.alt("job_card_hit", "crate_break"), center(), -6 if not Snd.has_sound("job_card_hit") else -1, 0.12, 0.0)
		owner_sys._popup_hit(self)
		return true
	func _process(dt: float) -> void:
		if want > 0.5 and hold > 0.0:
			hold -= dt
			if hold <= 0.0: drop()
		up = move_toward(up, want, dt * 6.0)
		hinge.rotation.x = lerpf(-PI / 2, 0.0, up)
		visible = up > 0.01

func _build_gallery() -> void:
	var pad: Vector3 = lay.gallery.pad
	for s in lay.gallery.slots:
		var p: Vector3 = s
		p.y = _floor_at(p, 4.0)
		if log_on: print("[jobs] gallery slot %s floor %.2f pad %.2f" % [p.snapped(Vector3.ONE * 0.1), p.y, pad.y])
		if absf(p.y - pad.y) > 0.6: continue     # something stands there (a shed, a stack): leave the slot out
		if not OS.get_cmdline_user_args().has("--no-plaza178"):
			# plaza178: the card must be in plain sight of the pad (no cradle arm, crate or hull between), at most nine of them
			if popups.size() >= 9: break
			var lq := PhysicsRayQueryParameters3D.create(pad + Vector3(0, 1.3, 0), p + Vector3(0, 1.2, 0)); lq.collision_mask = 1
			if not Game.main.get_world_3d().direct_space_state.intersect_ray(lq).is_empty(): continue
			if Vector2(p.x - pad.x, p.z - pad.z).length() < 4.0: continue
		var n := PopCard.new(); n.owner_sys = self; root.add_child(n); n.global_position = p
		n.look_at(Vector3(pad.x, p.y, pad.z), Vector3.UP); n.rotate_y(PI)
		var hg := Node3D.new(); n.add_child(hg); n.hinge = hg; hg.rotation.x = -PI / 2
		# a cardboard foreman: post, overalls, a round face with a scowl, a hard hat, a bullseye on the chest
		_mesh(_boxm(Vector3(0.08, 0.5, 0.08)), mats.dark, Vector3(0, 0.25, -0.05), hg)
		_mesh(_boxm(Vector3(0.9, 0.95, 0.05)), mats.overall, Vector3(0, 0.95, 0), hg)
		var face := _mesh(_cylm(0.33, 0.33, 0.05, 16), mats.skin, Vector3(0, 1.66, 0), hg); face.rotation.x = PI / 2
		var hat := _mesh(_cylm(0.2, 0.38, 0.22, 16), mats.yellow, Vector3(0, 1.98, 0), hg)
		hat.scale = Vector3(1, 1, 0.3)
		for sx in [-1.0, 1.0]:
			var brow := _mesh(_boxm(Vector3(0.2, 0.05, 0.02)), mats.dark, Vector3(sx * 0.12, 1.76, 0.04), hg); brow.rotation.z = sx * 0.35
			_mesh(_boxm(Vector3(0.06, 0.06, 0.02)), mats.dark, Vector3(sx * 0.12, 1.68, 0.04), hg)
		_mesh(_boxm(Vector3(0.22, 0.04, 0.02)), mats.dark, Vector3(0, 1.52, 0.04), hg)
		var bull := _mesh(_cylm(0.2, 0.2, 0.02, 16), mats.white, Vector3(0, 1.0, 0.035), hg); bull.rotation.x = PI / 2
		var dot := _mesh(_cylm(0.09, 0.09, 0.02, 12), mats.red, Vector3(0, 1.0, 0.045), hg); dot.rotation.x = PI / 2
		var sb := StaticBody3D.new(); sb.collision_layer = 0; sb.collision_mask = 0; sb.set_meta("owner", n)
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(1.0, 2.1, 0.4); cs.shape = sh; cs.position.y = 1.05
		sb.add_child(cs); hg.add_child(sb); n.body = sb
		n.visible = false
		popups.append(n)

func _popup_hit(_p: PopCard) -> void:
	if run.get("id", "") != "gallery": return
	run.hits = int(run.hits) + 1
	_log("hit %d" % int(run.hits))
	Snd.play("combo_up", -6, 0.0, 0.0, 1.0 + run.hits * 0.04)

# ---------------------------------------------------------------- build: stamps
func _build_stamps() -> void:
	for p0 in lay.stamps.plates:
		var p: Vector3 = p0
		p.y = _floor_at(p, 2.0)
		var n := Node3D.new(); root.add_child(n); n.global_position = p
		_mesh(_cylm(1.0, 1.05, 0.12, 24), mats.hazard, Vector3(0, 0.06, 0), n)
		var top := _mesh(_cylm(0.8, 0.8, 0.06, 24), mats.yellow, Vector3(0, 0.15, 0), n)
		var ring := _mesh(_cylm(0.95, 0.95, 0.02, 24), mats.pad, Vector3(0, 0.13, 0), n)
		_mesh(_boxm(Vector3(0.9, 0.02, 0.18)), mats.hazard, Vector3(0, 0.19, 0), n)
		# a floating arrow over each stamp still to do, so they read from across the yard
		var pm := PrismMesh.new(); pm.size = Vector3(0.7, 0.8, 0.2)
		var arrow := _mesh(pm, mats.ring, Vector3(0, 3.0, 0), n); arrow.rotation.z = PI
		arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plates.append({ node = n, pos = p, lit = false, top = top, ring = ring, arrow = arrow })

func _reset_plates() -> void:
	for pl in plates:
		pl.lit = false
		(pl.top as MeshInstance3D).material_override = mats.yellow
		(pl.ring as MeshInstance3D).material_override = mats.pad
		(pl.top as MeshInstance3D).position.y = 0.15
		(pl.arrow as Node3D).visible = true

func _on_slam(_hit: bool) -> void:
	if quiet or Game.player == null or plates.is_empty(): return
	var p: Vector3 = Game.player.global_position
	for pl in plates:
		if pl.lit: continue
		var d := Vector2(p.x - pl.pos.x, p.z - pl.pos.z).length()
		if d > 1.8 or absf(p.y - pl.pos.y) > 1.2: continue
		if run.is_empty():
			if not _can_start(): return
			run = { id = "stamps", phase = "go", t = 0.0, lit = 0 }
			_log("stamps started")
		elif run.id != "stamps": return
		pl.lit = true; run.lit = int(run.lit) + 1
		(pl.arrow as Node3D).visible = false
		(pl.top as MeshInstance3D).material_override = mats.green
		(pl.ring as MeshInstance3D).material_override = mats.pad_done
		var tw := (pl.top as Node3D).create_tween()
		tw.tween_property(pl.top, "position:y", 0.09, 0.08); tw.tween_property(pl.top, "position:y", 0.12, 0.2)
		FX.ring(pl.pos + Vector3(0, 0.2, 0), GREEN, 0.8)
		Snd.at(Snd.alt("job_stamp", "crane_slam"), pl.pos, -8 if not Snd.has_sound("job_stamp") else -2, 0.08, 0.0); Snd.play("combo_up", -5, 0.0, 0.0, 1.0 + run.lit * 0.06)
		if run.lit >= plates.size(): _finish_time("stamps", float(run.t))
		return

# ---------------------------------------------------------------- running
func _can_start() -> bool:
	if quiet and not test_on: return false
	if Game.input_locked or get_tree().paused: return false
	var st: Node = Game.story
	if st and st.get("active"): return false
	if J251.hold() and not test_on: return false
	if J498.city(): return false
	return true

const O736 := preload("res://scripts/level/o736/o736.gd")     # o736: sleeps while nobody can see it
const Rest736 := preload("res://scripts/level/o736/rest736.gd")
var _r_plates := Rest736.new(self, "stamp arrows", _pose_plates, func(): return plates.map(func(p): return p.arrow), Vector3(1, 1, 1))
var _r_cams := Rest736.new(self, "spy cams", _pose_cams, func(): return cams.map(func(c): return c.head_n), Vector3(1, 1, 1))

func _pose_plates(dt: float) -> void:
	for pl in plates:
		if not pl.lit: (pl.arrow as Node3D).position.y = 3.0 + sin(t * 3.0) * 0.25; (pl.arrow as Node3D).rotation.y += dt * 2.0

func _pose_cams(_dt: float) -> void:
	for c in cams:
		if not c.dead: c.head_n.rotation.y = sin(t * 0.7 + c.phase) * 0.9

func _physics_process(dt: float) -> void:
	t += dt
	var p: Node3D = Game.player
	if p == null or root == null: return
	if test_on: _autopilot(dt)
	var pp := p.global_position
	# pads: spin the tokens; step on one to start the countdown
	for id in pads:
		var pd: Dictionary = pads[id]
		(pd.token as Node3D).rotation.y += dt * 1.6
		(pd.token as Node3D).position.y = 2.3 + sin(t * 2.0) * 0.12
		var d := Vector2(pp.x - pd.pos.x, pp.z - pd.pos.z).length()
		var on := d < PAD_R and absf(pp.y - pd.pos.y) < 1.2
		if d > PAD_R + 1.2: pd.armed = true
		if on and pd.armed and run.is_empty() and _can_start() and p.get("grounded"):
			pd.armed = false
			_start(id)
	_tick_run(dt, pp)
	# idle drone hovers over its pad
	if drone and run.get("id", "") != "courier":
		drone.global_position = (lay.courier.path[0] as Vector3) + Vector3(0, sin(t * 1.7) * 0.2, 0)
		drone.rotation.y += dt * 0.4
	for r in drone_rotors: (r as Node3D).rotation.y += dt * 40.0
	_r_plates.run(dt)
	# spy cams swivel, their lamps blink
	_r_cams.run(dt)
	var red_e := 1.0 + 5.0 * float(fmod(t, 1.2) < 0.25)
	if mats.red.emission_energy_multiplier != red_e: mats.red.emission_energy_multiplier = red_e   # perf193: write on a change only
	# first-time lines and the stallkeeper
	near_t -= dt
	if near_t <= 0.0:
		near_t = 0.25
		_near_lines(pp)
	if not run.is_empty() or result.get("t", 0.0) > 0.0: card.queue_redraw()
	if result.get("t", 0.0) > 0.0:
		result.t = float(result.t) - dt
		if result.t <= 0.0: card.queue_redraw()

func _near_lines(pp: Vector3) -> void:
	var spots := { sprint = lay.sprint.pad, cams = lay.cams.npc, courier = lay.courier.pad, gallery = lay.gallery.pad, stamps = lay.stamps.plates[0] }
	for id in spots:
		if not enabled(id): continue
		if id == "sprint" and preload("res://scripts/level/open237/open237_live.gd").W680 and preload("res://scripts/level/open495/open495.gd").grounded(): continue      # w680: Dodger is a wreck on the pile until the launch, no races yet
		var s: Vector3 = spots[id]
		if Vector2(pp.x - s.x, pp.z - s.z).length() > (7.0 if id != "stamps" else 9.0) or absf(pp.y - s.y) > 4.0: continue
		var k: String = "hint:job_" + id
		if Game.data.collected.get(k, false) or quiet or J498.city() or preload("res://scripts/level/voice498/voice498.gd").hush(): continue   # voice498: nor over its result card
		# the job's intro line, in the next quiet moment while Vesk is still near it (teaching director)
		var line: Array = LINES[id]
		var vid: String = LINE_VOICE.get(id, "")
		var show := func():
			_say(line[0], line[1], vid)
			return 1.2 + str(line[1]).length() * 0.06
		preload("res://scripts/systems/teach.gd").request("job_" + id, show, { prio = 2, ttl = 3.0 })
	if npc:
		var dn := pp.distance_to(npc.global_position)
		# Mabbet chats: a nag when Vesk comes back with cameras still up, a goodbye as he leaves once they're gone
		var close := dn < 6.0
		if close != npc_near and not quiet and not preload("res://scripts/level/voice498/voice498.gd").hush() and Game.data.collected.get("hint:job_cams", false) and t > npc_cd:
			var done: bool = record("cams").get("done", false)
			if close and not done: Snd.bark("mabbet", "nag", 0.8); npc_cd = t + 30.0
			elif not close and done and dn < 9.0: Snd.bark("mabbet", "bye", 0.8); npc_cd = t + 45.0
		if close and not npc_near: npc_near_at = t
		npc_near = close
		var fear: String = preload("res://scripts/level/t1128/t1128.gd").mabbet(npc, npc_anim)      # t1128: she minds the bots
		_npc_play(fear if fear != "" else preload("res://scripts/level/l763/l763.gd").mabbet("wave" if dn < 6.0 and not record("cams").get("done", false) else ("hop" if dn < 6.0 else "idle"), t - npc_near_at))      # l795: with pauses
		if dn < 6.0 and fear == "":
			var to := pp - npc.global_position
			npc.rotation.y = lerp_angle(npc.rotation.y, atan2(to.x, to.z), 0.3)

func _start(id: String) -> void:
	run = { id = id, phase = "count", t = 0.0, count = COUNT_T, beep = 4 }
	if id == "sprint":
		run.next = 0
		for i in rings.size():
			rings[i].visible = true
			(rings[i].get_child(0) as MeshInstance3D).material_override = mats.ring if i == 0 else mats.ring_dim
	elif id == "courier":
		run.drone_t = float(job("courier").par)
	elif id == "gallery":
		run.hits = 0; run.popped = 0; run.next_pop = 0.6
		run.order = []
		var rng := RandomNumberGenerator.new(); rng.seed = 7 + int(t * 10.0)
		var last := -1
		for i in int(job("gallery").total):
			var k := rng.randi() % popups.size()
			if k == last: k = (k + 1 + rng.randi() % (popups.size() - 1)) % popups.size()
			run.order.append(k); last = k
	J495.started(self)
	_log("%s countdown" % id)

func _tick_run(dt: float, pp: Vector3) -> void:
	if run.is_empty(): return
	var id: String = run.id
	var st: Node = Game.story
	if st and st.get("active"): _abort("A FIGHT BROKE OUT"); return
	if run.phase == "count":
		var pad: Vector3 = pads[id].pos
		if Vector2(pp.x - pad.x, pp.z - pad.z).length() > PAD_R + 0.8:
			_abort("" if J495.passing(run) else "FALSE START! WAIT FOR GO"); return
		run.count = float(run.count) - dt
		var b := int(ceil(run.count))
		if b < int(run.beep):
			run.beep = b
			if b > 0: P500.feel("beep"); Snd.play(Snd.alt("job_beep", "ui_move"), -2, 0.0, 0.0, 0.9)
		if run.count <= 0.0:
			run.phase = "go"; run.t = 0.0
			Snd.play(Snd.alt("job_go", "panic_pa_chime" if Snd.has_sound("panic_pa_chime") else "checkpoint"), -4, 0.0, 0.0)
			if id == "courier": _drone_snd(true)
			P500.feel("go")
			_log("%s GO" % id)
		return
	run.t = float(run.t) + dt
	match id:
		"sprint":
			var i: int = run.next
			var r: Dictionary = lay.sprint.rings[i]
			if (pp + Vector3(0, 0.9, 0)).distance_to(r.pos) < float(r.r):
				rings[i].visible = false
				FX.ring(r.pos, GOLD, 0.6)
				Snd.play(Snd.alt("job_ring", "combo_up"), -4, 0.0, 0.0, 1.0 + i * 0.07)
				run.next = i + 1
				if run.next >= rings.size(): _finish_time("sprint", float(run.t)); return
				P500.feel("ring")
				(rings[run.next].get_child(0) as MeshInstance3D).material_override = mats.ring
			if run.t > job("sprint").par * 2.2: _abort("OUT OF TIME"); return
			if pp.distance_to(r.pos) > 45.0: _abort("OFF THE COURSE"); return
		"courier":
			var dur: float = run.drone_t
			var u := clampf(run.t / dur, 0.0, 1.0)
			var e := u * u * (3.0 - 2.0 * u) * 0.25 + u * 0.75     # a quick lift-off, then a steady cruise
			var L := _path_len()
			var dp := _drone_at(e * L)
			var ahead := _drone_at(minf(e * L + 1.0, L))
			drone.global_position = dp + Vector3(0, sin(t * 6.0) * 0.08, 0)
			if (ahead - dp).length() > 0.01: drone.rotation.y = lerp_angle(drone.rotation.y, atan2(ahead.x - dp.x, ahead.z - dp.z), 0.2)
			var fr: Dictionary = lay.courier.finish
			if pp.distance_to(fr.pos) < float(fr.r) or (Rect2(0, -57, 6, 7).has_point(Vector2(pp.x, pp.z)) and absf(pp.y - 6.6) < 1.5):
				_finish_time("courier", float(run.t)); return
			if run.t >= dur + 0.2 and not run.has("drone_in"):
				run.drone_in = true
				Snd.at("os_horn", dp, -4, 0.0, 0.0)
				_courier_say("courier_win_1")
			if run.t > dur + 1.5: _abort("THE COURIER WON. TRY AGAIN!"); return
			if J496.off_course(pp, dp, lay.courier.path): _abort("OFF THE COURSE"); return
		"gallery":
			var total := int(job("gallery").total)
			run.next_pop = float(run.next_pop) - dt
			if run.next_pop <= 0.0 and int(run.popped) < total:
				var k: int = run.order[run.popped]
				var pu: PopCard = popups[k]
				for step in popups.size():     # that slot is still up or folding away: the next free one
					if pu.up < 0.02 and pu.dead: break
					k = (k + 1) % popups.size(); pu = popups[k]
				pu.raise(2.1)
				_log("pop %d: slot %d" % [int(run.popped), k])
				run.popped = int(run.popped) + 1
				run.next_pop = 1.6
			if int(run.popped) >= total and popups.all(func(q): return q.want < 0.5 and q.up < 0.02):
				_finish_score("gallery", int(run.hits)); return
			if pp.distance_to(pads.gallery.pos) > 30.0: _abort("TOO FAR FROM THE GALLERY"); return
		"stamps":
			if run.t > job("stamps").par:
				Snd.play("os_horn", -2, 0.0, 0.0)
				_abort("SHIFT HORN! %d/%d STAMPS" % [int(run.lit), plates.size()]); return
			if pp.distance_to(plates[0].pos) > 40.0: _abort("LEFT THE SORTING WORKS"); return

func _abort(why: String) -> void:
	if run.is_empty(): return
	_log("%s called off: %s" % [run.id, why])
	_cleanup(run.id)
	if why != "" and not J497.called_off(self, why): P500.feel("fail"); _result("TRY AGAIN", why, RED); Snd.play(Snd.alt("job_fail", "shop_deny"), -6 if not Snd.has_sound("job_fail") else -3, 0.0, 0.0)
	run = {}

func _cleanup(id: String) -> void:
	match id:
		"sprint": for r in rings: r.visible = false
		"gallery": for q in popups: q.drop()
		"stamps": _reset_plates()
		"courier": _drone_snd(false)

func _finish_time(id: String, secs: float) -> void:
	secs = J497.judged(secs)
	var j := job(id)
	var r := record(id)
	var prev_best := float(r.get("best", INF))
	var par: float = j.par
	var gold: float = j.gold
	if id == "courier": gold = par - 2.0
	par = J495.par_for(run, par)
	var ok := secs <= par
	var first: bool = ok and not r.get("done", false)
	var gold_now: bool = secs <= gold and not r.get("gold", false)
	if ok:
		r.done = true
		if secs < prev_best: r.best = snappedf(secs, 0.01)
		if secs <= gold: r.gold = true
		J495.keep(id, r, run, secs < prev_best)
		_set_record(id, r)
		if pads.has(id): (pads[id].face as MeshInstance3D).material_override = mats.pad_done
	var sub := fmt_time(secs)
	if ok and secs < prev_best and prev_best < INF: sub += "   NEW BEST!"
	if id == "courier": sub = J497.beat_by("Beat the drone by %.1f s" % (par - secs), par - secs) if ok else sub
	_result(j.name + (": GOLD!" if secs <= gold else (": DONE!" if ok else ": TOO SLOW")), sub, GOLD if secs <= gold else (GREEN if ok else RED))
	_stinger(secs <= gold, ok)
	if id == "courier" and ok: _courier_say("courier_lose_1")
	_log("%s finished in %.2f s (par %.1f, gold %.1f): %s" % [id, secs, par, gold, "gold" if secs <= gold else ("clear" if ok else "slow")])
	_pay(id, first, gold_now)
	_cleanup(id)
	run = {}
	Game.save()

func _finish_score(id: String, n: int) -> void:
	var j := job(id)
	var r := record(id)
	var ok := n >= int(j.par)
	var first: bool = ok and not r.get("done", false)
	var gold_now: bool = n >= int(j.gold) and not r.get("gold", false)
	if n > int(r.get("best", -1)): r.best = n
	if ok: r.done = true
	if n >= int(j.gold): r.gold = true
	_set_record(id, r)
	if ok and pads.has(id): (pads[id].face as MeshInstance3D).material_override = mats.pad_done
	_result(j.name + (": GOLD!" if n >= int(j.gold) else (": DONE!" if ok else ": NOT QUITE")), "%d/%d HIT" % [n, int(j.total)], GOLD if n >= int(j.gold) else (GREEN if ok else RED))
	_stinger(n >= int(j.gold), ok)
	_log("%s finished: %d/%d (clear %d, gold %d)" % [id, n, j.total, j.par, j.gold])
	_pay(id, first, gold_now)
	run = {}
	Game.save()

func _pay(id: String, first: bool, gold_now: bool) -> void:
	var j := job(id)
	var at: Vector3 = Game.player.global_position + Vector3(0, 1.5, 0)
	if first:
		preload("res://scripts/level/dodger496/dodger496.gd").job_done()     # dodger496: Dodger cheers the first one
		if Game.combat: Game.combat.drop_nuts(at, int(j.nuts))
		if not Snd.has_sound("job_finish"):   # (the finish stinger already played)
			Snd.play("victory_sting" if Snd.has_sound("victory_sting") else "checkpoint", -4, 0.0, 0.0)
		if Game.hud and Game.hud.has_method("toast"): Game.hud.toast("SIDE JOB DONE", "%s: +%d sprockets" % [j.name, int(j.nuts) * 10], GREEN, 4.0, "star")
	if gold_now:
		Game.collect("washer", "job_" + id)
		Snd.play("washer_pickup", -3, 0.0, 0.0)
	if first or gold_now: _log("%s paid: first=%s gold=%s" % [id, first, gold_now])

func _result(title: String, sub: String, col: Color) -> void:
	result = { title = title, sub = sub, col = col, t = 3.6 }

## a line in the subtitle strip; voiced when its file is there (Snd.voice shows the same text as the subtitle)
func _say(who: String, text: String, vid := "") -> void:
	if vid != "" and Snd.has_voice(vid) and Snd.voice(vid) > 0.0: return
	if Game.hud and Game.hud.has_method("_subtitle"): Game.hud._subtitle("", who, text)

## end of a run: gold fanfare, a clear jingle, or a sad trombone (old build: only the fail buzz)
func _stinger(gold: bool, ok: bool) -> void:
	P500.feel("best" if gold else ("done" if ok else "fail"))
	if Snd.has_sound("job_finish"): Snd.play("job_gold" if gold else ("job_finish" if ok else "job_fail"), -3 if ok else -4, 0.0, 0.0)
	elif not ok: Snd.play("shop_deny", -6, 0.0, 0.0)

## the courier drone talks over its little radio (only near the course)
func _courier_say(vid: String) -> void:
	if drone and Game.player and Game.player.global_position.distance_to(drone.global_position) < 45.0 \
			and not (Snd.voice_player and Snd.voice_player.playing):
		Snd.voice(vid)

## the courier drone's rotors: a quiet hover hum by its pad, louder and higher while it races
var drone_snd: AudioStreamPlayer3D
func _drone_snd(racing: bool) -> void:
	if drone == null: return
	if drone_snd == null or not is_instance_valid(drone_snd):
		drone_snd = Snd.loop3("job_courier_loop", drone, -12.0, 3.0, 28.0)
		if drone_snd == null: return
	drone_snd.volume_db = -1.0 if racing else -12.0
	drone_snd.pitch_scale = 1.18 if racing else 1.0
	drone_snd.unit_size = 6.0 if racing else 3.0
	drone_snd.max_distance = 60.0 if racing else 28.0

func _log(s: String) -> void:
	if log_on or test_on: print("[jobs] ", s)

# ---------------------------------------------------------------- HUD card
## the parts of the running card that stay the same (o958)
func _card_face(ci: Control, cx: float, j: Dictionary) -> void:
	var r := Rect2(cx - 260.0, 22, 520.0, 84.0)
	A497.card_xf(ci, Vector2(cx, 22))
	HD.panel(ci, r, GOLD, 16, 0.0, 0.95)
	var bc := Vector2(r.position.x + 44, r.get_center().y)
	HD.badge(ci, bc, 26, GOLD)
	HD.icon(ci, j.icon, bc, 15, GOLD)
	HD.text(ci, head, Vector2(r.position.x + 82, r.position.y + 36), j.name, 24, Color(1, 0.88, 0.5), 0, 6)

func _draw_card() -> void:
	if get_tree().paused or run.is_empty() or job(run.id).is_empty(): O958.gone(card)
	if get_tree().paused: return
	var vp := card.get_viewport_rect().size
	var cx := vp.x * 0.5
	if not run.is_empty() and not job(run.id).is_empty():   # (a qa stand-in run has no card)
		var j := job(run.id)
		var w := 520.0; var h := 84.0
		var r := Rect2(cx - w * 0.5, 22, w, h)
		if O958.ON:
			O958.face(card, [run.id, cx, A497.card()], _card_face.bind(cx, j))
			A497.card_xf(card, Vector2(cx, 22))
		else: _card_face(card, cx, j)
		var tm := fmt_time(float(run.t)) if run.phase == "go" else "READY"
		J497.clock(card, head, Vector2(r.end.x - 22, r.position.y + 50), tm, 36, J495.timer_col(run), 7)
		HD.text(card, body, Vector2(r.position.x + 82, r.position.y + 64), J495.status(self, _status_line()), 16, Color(0.86, 0.93, 1.0), 0, 4)
		card.draw_set_transform(Vector2.ZERO)
		if run.phase == "count":
			var n := int(ceil(run.count))
			var k := 1.0 - fmod(run.count, 1.0)
			card.draw_set_transform(Vector2(cx, vp.y * 0.36), 0.0, Vector2.ONE * lerpf(1.6, 1.0, minf(k * 3.0, 1.0)))
			HD.text(card, head, Vector2(0, 30), str(n), 96, GOLD, 1, 10, clampf(1.4 - k, 0.0, 1.0))
			card.draw_set_transform(Vector2.ZERO)
		elif run.t < 0.8:
			card.draw_set_transform(Vector2(cx, vp.y * 0.36), 0.0, Vector2.ONE * lerpf(1.5, 1.0, minf(run.t * 4.0, 1.0)))
			HD.text(card, head, Vector2(0, 30), "GO!", 96, GREEN, 1, 10, clampf((0.8 - run.t) * 2.0, 0.0, 1.0))
			card.draw_set_transform(Vector2.ZERO)
	if result.get("t", 0.0) > 0.0:
		var a := clampf(float(result.t) / 0.5, 0.0, 1.0)
		var age := 3.6 - float(result.t)
		var s := lerpf(1.5, 1.0, clampf(age / 0.2, 0.0, 1.0))
		card.draw_set_transform(Vector2(cx, vp.y * A497.result_y(0.26)), -0.04, Vector2(s, s) * A497.card())
		var w := 460.0; var h := 90.0
		HD.panel(card, Rect2(-w * 0.5, -h * 0.5, w, h), result.col, 14, 0.1, a * 0.95)
		HD.text(card, head, Vector2(0, -4), result.title, 32, (result.col as Color).lerp(Color.WHITE, 0.3), 1, 7, a)
		HD.text(card, body, Vector2(0, 28), result.sub, 17, Color(0.92, 0.94, 1.0), 1, 4, a)
		card.draw_set_transform(Vector2.ZERO)

func _status_line() -> String:
	var j := job(run.id)
	match run.id:
		"sprint": return "GATES %d/%d     PAR %s   GOLD %s" % [int(run.get("next", 0)), rings.size(), fmt_time(j.par), fmt_time(j.gold)]
		"courier":
			if run.phase != "go": return "Beat the drone to the Mast terminal"
			var left := float(run.drone_t) - float(run.t)
			return ("DRONE LANDS IN %.1f S" % left) if left > 0.0 else "THE DRONE'S DOWN! HURRY!"
		"gallery": return "HITS %d/%d     CLEAR %d   GOLD %d" % [int(run.get("hits", 0)), int(j.total), int(j.par), int(j.gold)]
		"stamps": return "STAMPS %d/%d     HORN AT %s   GOLD %s" % [int(run.get("lit", 0)), plates.size(), fmt_time(j.par), fmt_time(j.gold)]
	return ""

# ---------------------------------------------------------------- --challenge-test
func _tp(pos: Vector3, yaw: float) -> void:
	var p: CharacterBody3D = Game.player
	for a in ["move_forward", "jump", "hook", "dash", "melee", "move_left", "move_right"]: Input.action_release(a)
	p.set("riding", false); p.set("swing_hook", null)
	p.global_position = pos + Vector3(0, 0.1, 0); p.velocity = Vector3.ZERO; p.set("respawn_pos", p.global_position)
	p.set("face_yaw", yaw); Game.cam.yaw = yaw

## steps: [time after GO, action, press]; aim: waypoints the camera is turned toward in order (each passed at
## 0.9 m); dash_rail: tap dash every 0.6 s while grinding
func _autopilot(dt: float) -> void:
	if auto.is_empty(): return
	var p: CharacterBody3D = Game.player
	auto.t = float(auto.t) + dt
	var steps: Array = auto.steps
	while int(auto.i) < steps.size() and float(auto.t) >= float(steps[auto.i][0]):
		var s: Array = steps[auto.i]
		if s[1] == "hook" and s[2] and p.get("hook_target") == null: break
		if s[2]: Input.action_press(s[1])
		else: Input.action_release(s[1])
		auto.i = int(auto.i) + 1
	var aim: Array = auto.get("aim", [])
	if int(auto.ai) < aim.size() and not p.get("riding") and p.get("swing_hook") == null:
		var w: Vector3 = aim[auto.ai]
		var d := Vector2(w.x - p.global_position.x, w.z - p.global_position.z)
		if d.length() < 0.9: auto.ai = int(auto.ai) + 1
		else: Game.cam.yaw = atan2(d.x, d.y)
	if auto.get("dash_rail", false) and p.get("riding"):
		auto.dt = float(auto.get("dt", 0.0)) - dt
		if auto.dt <= 0.0: auto.dt = 0.6; Input.action_press("dash")
		else: Input.action_release("dash")

func _wait_run(limit: float) -> void:
	var t0 := t
	while not run.is_empty() and t - t0 < limit:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func _wait_go(limit := 6.0) -> bool:
	var t0 := t
	while t - t0 < limit:
		if run.get("phase", "") == "go": return true
		await get_tree().physics_frame
	return false

## --jobs-shot: Vesk at a job, mid-run, for a screenshot
func _shot(id: String) -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.8): return
	while root == null or plates.is_empty():
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	match id:
		"menu":
			var m: Node = Game.main.get_node_or_null("Menus")
			if m: m.open_pause(); m._open_moves(); m._moves_show("jobs")
		"sprint":
			_tp(Vector3(-5.1, 6.0, 96.0) + Vector3(0, 0, 4), PI)
			_start("sprint"); run.phase = "go"; run.t = 2.4; run.next = 1
			for i in rings.size(): (rings[i].get_child(0) as MeshInstance3D).material_override = mats.ring if i == 1 else mats.ring_dim
			_tp(Vector3(0, 6.1, 97.5), PI)
		"cams":
			_tp(lay.cams.npc + Vector3(1.8, 0, -4.5), 0.35)
		"courier":
			_tp(lay.courier.pad + Vector3(-2.5, 0, 0), PI / 2)
			Game.cam.yaw = PI / 2
		"gallery":
			_tp(lay.gallery.pad + Vector3(0, 0, -2.0), 0.0)
			_start("gallery"); run.phase = "go"; run.t = 6.3; run.hits = 3; run.popped = 99
			for k in [0, 2, 4]: if k < popups.size(): popups[k].raise(30.0)
		"stamps":
			_tp(Vector3(-33, 0, 106), PI * 0.8)
			_start_stamps_shot()

func _start_stamps_shot() -> void:
	run = { id = "stamps", phase = "go", t = 4.7, lit = 2 }
	for i in 2:
		plates[i].lit = true; (plates[i].top as MeshInstance3D).material_override = mats.green

func _test() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.5): return
	while root == null or plates.is_empty():
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var res := {}
	var d = Game.data.get("side_jobs", {})
	if d is Dictionary:
		for id in test_ids: d.erase(id)
		if "cams" in test_ids: d.erase("cams_hit")
	for id in test_ids: Game.data.collected.erase("skyharbor:washer:job_" + id)
	var nuts0 := Game.nuts()
	for id in test_ids:
		auto = {}
		result = {}
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.3): return
		var ok := false
		match id:
			"sprint": ok = await _test_sprint(true)
			"sprint_easy": ok = await _test_sprint(false)
			"cams": ok = await _test_cams()
			"courier": ok = await _test_courier()
			"gallery":
				if enabled("gallery"): ok = await _test_gallery()
				else: ok = await _test_gallery_off()
			"gallery_off": ok = await _test_gallery_off()
			"stamps": ok = await _test_stamps()
			"abort": ok = await _test_abort()
		auto = {}
		for a in ["move_forward", "jump", "hook", "dash", "melee", "move_left", "move_right"]: Input.action_release(a)
		var r := record(id)
		if id == "sprint_easy": _set_record("sprint", {}); Game.data.collected.erase("skyharbor:washer:job_sprint")
		print("[jobs-test] %s %s  record=%s  washer=%s" % ["PASS" if ok else "FAIL", id, r, Game.is_collected("washer", "job_" + id)])
		res[id] = ok
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 2.5): return   # the sprocket pickups stream in
	Game.save()
	var saved = JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH))
	var keep: bool = saved is Dictionary and saved.get("side_jobs", {}) is Dictionary
	for id in test_ids:
		if job(id).is_empty(): continue
		if res.get(id, false) and not (keep and (saved.side_jobs as Dictionary).has(id)): keep = false
	print("[jobs-test] sprockets %d -> %d, saved to disk: %s, menu rows: %d, done %s" % [nuts0, Game.nuts(), keep, rows().size(), done_count()])
	print("[jobs-test] done: %d/%d passed" % [res.values().count(true), res.size()])
	get_tree().quit(1 if res.values().has(false) else 0)   # flake499: a FAIL sets the exit code

## dash: tap dash along the cable (should make gold); without it the run must still beat par
func _test_sprint(dash: bool) -> bool:
	var L: Dictionary = lay.sprint
	_tp(L.pad, L.yaw)
	if not await _wait_go(): print("   no countdown"); return false
	auto = { t = 0.0, i = 0, ai = 0, dash_rail = dash, steps = [[0.0, "move_forward", true]],
		aim = [Vector3(-5.1, 0, 98.6), Vector3(-4.6, 0, 96.2), Vector3(0, 0, 96.2), Vector3(0, 0, 90)] }
	await _wait_run(25.0)
	var r := record("sprint")
	print("   sprint (dash %s) end at %s, best %s" % [dash, Game.player.global_position, r.get("best", "-")])
	return r.get("gold" if dash else "done", false)

func _test_courier() -> bool:
	var L: Dictionary = lay.courier
	_tp(L.pad + Vector3(1.0, 0, 0), L.yaw)
	if not await _wait_go(): print("   no countdown"); return false
	_tp(Vector3(-50.6, 8.8, -40.0), L.yaw)    # the pad is a metre in from the platform's north lip; the blind swing script was tuned from the lip itself
	auto = { t = 0.0, i = 0, ai = 0, steps = [[0.0, "move_forward", true], [0.05, "hook", true], [0.1, "hook", false], [0.45, "hook", true], [0.5, "hook", false], [9.0, "move_forward", false]]}
	await _wait_run(25.0)
	var r := record("courier")
	print("   courier end at %s, best %s (drone %.1f s)" % [Game.player.global_position, r.get("best", "-"), job("courier").par])
	return r.get("done", false)

func _test_gallery() -> bool:
	var L: Dictionary = lay.gallery
	_tp(L.pad, L.yaw)
	if not await _wait_go(): print("   no countdown"); return false
	# a shot at each foreman a moment after it stands up (the hit goes through combat like a bolt would)
	var t0 := t
	var seen := {}
	while not run.is_empty() and t - t0 < 40.0:
		for q in popups:
			if not q.dead and q.up >= 0.99 and not seen.has(q.get_instance_id()):
				seen[q.get_instance_id()] = true
				var from: Vector3 = Game.player.global_position + Vector3(0, 1.2, 0)
				Game.combat._hit(q, 3.0, q.center(), (q.center() - from).normalized(), "arc_lancer")
		await get_tree().physics_frame
		for q in popups: if q.dead: seen.erase(q.get_instance_id())
	var r := record("gallery")
	print("   gallery best %s" % r.get("best", "-"))
	return r.get("gold", false)

## gal191: level 1 has no gallery. The other jobs are all there and nothing of the gallery is left in the world, the menu
## list, the counts, the pickup list or the hint signs, and a gallery record from an old save is ignored without errors.
func _test_gallery_off() -> bool:
	var ids: Array = active().map(func(j): return j.id)
	var want := ["sprint", "cams", "courier", "stamps"]
	var ok_ids := enabled("gallery") or ids == want
	var ok_world: bool = not pads.has("gallery") and popups.is_empty() and pads.has("sprint") and pads.has("courier") and plates.size() == 5
	var spots: Array = Game.level.get("pickup_spots")
	var ok_pick: bool = enabled("gallery") or not spots.any(func(s): return str(s.get("id", "")) == "job_gallery")
	var ok_row: bool = enabled("gallery") or not rows().any(func(r): return r.id == "gallery")
	var ok_sign := true
	for n in Game.level.find_children("*", "Label3D", true, false):
		if "POP-UP" in str((n as Label3D).text).to_upper(): ok_sign = false
	# an old save that recorded gallery progress
	var d = Game.data.get("side_jobs", {})
	if not (d is Dictionary): d = {}
	var had = d.get("gallery", null)
	d["gallery"] = { done = true, gold = true, best = 12 }; Game.data["side_jobs"] = d
	var dc := done_count()
	var ok_old: bool = enabled("gallery") or (dc.y == 4 and dc.x <= 4 and rows().size() == 4)
	if had == null: d.erase("gallery")
	else: d["gallery"] = had
	print("   gallery off: jobs %s, world %s, pickups %s, menu %s, signs %s, old save %s (%s)" % [ids, ok_world, ok_pick, ok_row, ok_sign, ok_old, dc])
	return ok_ids and ok_world and ok_pick and ok_row and ok_sign and ok_old

func _test_cams() -> bool:
	# where each camera ended up (roof / arch / truss / pole), then a hit on each through combat
	for c in cams:
		var below := _floor_at(c.global_position, -0.2)
		print("   cam %d at %s, floor %.1f m below" % [c.index, c.global_position.snapped(Vector3.ONE * 0.1), c.global_position.y - below])
	# walk up to Mabbet for her line first
	_tp(lay.cams.npc + Vector3(0, 0, -3), 0.0)
	await get_tree().create_timer(0.6).timeout
	for c in cams:
		if c.dead: continue
		var from: Vector3 = c.center() + Vector3(0, 0, 4)
		Game.combat._hit(c, 3.0, c.center(), (c.center() - from).normalized(), "arc_lancer")
		await get_tree().create_timer(0.2).timeout
	return record("cams").get("done", false) and _cams_hit().size() == cams.size()

func _test_stamps() -> bool:
	# real slams: from the floor beside each stamp, a jump, the jetpack jump, and melee near the top
	for pl in plates:
		_tp(pl.pos, 0.0)
		await get_tree().create_timer(0.3).timeout
		auto = { t = 0.0, i = 0, ai = 0, steps = [[0.0, "jump", true], [0.3, "jump", false], [0.36, "jump", true], [0.5, "jump", false]] }
		await get_tree().create_timer(0.75).timeout
		auto = {}
		Input.action_press("melee")
		await get_tree().physics_frame
		await get_tree().physics_frame
		Input.action_release("melee")
		var t0 := t
		while not Game.player.get("grounded") and t - t0 < 2.0: await get_tree().physics_frame
		await get_tree().create_timer(0.25).timeout
		print("   stamp at %s lit=%s" % [pl.pos, pl.lit])
	return record("stamps").get("done", false)

func _test_abort() -> bool:
	# start the sprint, then step off the pad during the countdown (false start), then start again and leave
	var L: Dictionary = lay.sprint
	_tp(L.pad, L.yaw)
	await get_tree().create_timer(1.0).timeout
	var counted: bool = run.get("phase", "") == "count"
	_tp(L.pad + Vector3(4, 0, 0), L.yaw)
	await get_tree().create_timer(0.3).timeout
	var false_start := run.is_empty()
	_tp(L.pad, L.yaw)
	var went := await _wait_go()
	_tp(Vector3(0, 0.1, 20), PI)
	await get_tree().create_timer(0.4).timeout
	var off_course := run.is_empty()
	print("   countdown %s, false start cancels %s, GO %s, leaving cancels %s, rings hidden %s" % [counted, false_start, went, off_course, rings.all(func(r): return not r.visible)])
	return counted and false_start and went and off_course
