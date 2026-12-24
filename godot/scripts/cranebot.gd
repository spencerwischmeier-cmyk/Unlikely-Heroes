extends Node3D
## Crane Bot: Foreman Grudd's heavy lifter and Skyharbor's boss. A tracked crane with a magnet on a jib.
##
## Phase 1 (100-50%)
##   Magnet slam  the magnet tracks Vesk while a red ring marks where it will land, then it drops.
##                The magnet drags the arena's steel crates toward the impact (they glow and rattle
##                while it charges); a sliding crate knocks Vesk over.
##   Rivet fan    a fan of hot rivets from the cab (the cab lights up and the boom dips first)
##   Work crew    (below 75%) drops Scrap Rollers. Wrench them back into the crane for big damage.
## Phase change (50%)
##   It drives to the middle, rips its jib off the turret and slams down outriggers. A grind rail
##   lights up along its track, running up to the cab.
## Phase 2 (50-0%)
##   Jib sweep    it lowers the jib (a ring shows its reach) and spins it like a sweeper: double jump
##                over it (or stand on the tracks)
##   Rivet fan, Work crew as before
##   Cab strike   grinding the track rail all the way up rams the cab: big bonus damage, the crane is
##                stunned for a few seconds (and takes extra damage), and the rail cools down
## Last stand (below 25%, phase 2)
##   Quake stomp  it rears up on its tracks (a ring at its feet, the lamps strobe), then crashes down and
##                sends two shockwave rings rolling out across the yard: jump each ring as it reaches you
##                (boss495: one ring from the rip on, two in the last stand; a rivet fan follows each stomp)
## Feel (`--no-boss-feel` turns all of this off): the rivet fan shows its aim lines and locks them a
## beat before it fires; big hits (3+) rock the turret, knock bolts off and freeze the frame a moment,
## and a 6+ hit during the fan wind-up jams the volley; the phase change opens with a slow-motion
## roar, the outrigger slam shoves Vesk and the bots back and red alarm lights come on round the
## arena; the death throes hiccup and the last blast throws the cab and magnet.
## The cab is the weak point. Intro: it drops out of the sky onto a warning ring. Death: it shakes
## itself apart, tips over and bursts.
## Breather (`--no-boss-repair`): when the outriggers slam down at the phase change, the torn jib's tool
## locker bursts and tosses repair cells (3 on Relaxed and Normal, 2 on Spicy) to land beside Vesk, so a
## player who scraped through phase 1 starts phase 2 with a little hull back (a full hull gains nothing).
## Sweep grace (`--no-sweep-grace`): the jib hits Vesk at most once per sweep; the hit throws him clear,
## and a second lap catching him while he is still getting up read as unfair (it was 1 in 5 hit sweeps).
##
## Finale kit (scripts/chars/crane_finale.gd, `--no-boss-mechanics`): yard magnets, the overhead crane's
## counterweight, blast shutters (Vent Lance), rivet buzzers (Airburst / Hive Lock), a magnet short (Petal Punch),
## a Dodger Ping weak point and Patch Drones late in phase 2. It stuns the crane through kit_stun().
##
## Polish (scripts/chars/crane_polish.gd, `--no-boss-polish`): camera beats on the jib rip, the last stand and the
## final blow; OVERTIME, a last-stand opening beat (Grudd on the yard speaker) leading into LIVE DECK, the new
## last-stand attack (alternate floor plates go live with a fair tell; dark plates, the rust blocks or a hop are
## safe; then its fuse blows and it is drained); hit sparks, armour shedding at health marks, clangs on the rip.
##
## boss33 (`--no-boss33` turns all of it off: the fight as before):
##   Spec          the level's numbers and parts come from scripts/chars/crane_spec.gd (`spec`, set before spawn();
##                 level 1 by default, mk2() for the level 12 rematch): health, timings, rivets, crew, sweep speed,
##                 which finale-kit parts, Live Deck or not, the teaching knobs below.
##   Focus         (`--no-boss33-focus`) level 1 leaves out the blast shutters, rivet buzzers and Patch Drones (kept
##                 for the Mk II): one new idea per phase instead of a dozen.
##   Sweep teach   (`--no-boss33-sweep`) phase 2 opens on a jib sweep, and its first two sweeps are slow single laps
##                 with a longer wind-up and a JUMP! call just before the jib reaches Vesk.
##   Grind window  (`--no-boss33-grind`) after each phase 2 sweep the jib jams in the deck for a few seconds: the
##                 crane strains and holds fire, the track rail unlocks and pulses gold with a ring at its foot
##                 (GRIND! the first two times). Sweep, jump, grind, ram the cab: the plan's loop as one beat.
##
## API used by story.gd: combat, player, spawn_roller (Callable(pos)), spawn(pos, area), signals
## half and dead_at(pos); also center()/damage()/dead for the "targets" group. Emits Game.boss_health.

signal dead_at(pos: Vector3)
signal half

const R507 := preload("res://scripts/level/rail507/rail507.gd")      # the wrecked jib's rail up close (PC)
const MagnetCrate := preload("res://scripts/magnet_crate.gd")
const G931 := preload("res://scripts/level/g931/g931.gd")     # g931: he falls on the floor, not into it
const O696 := preload("res://scripts/level/o696/o696.gd")   # o696: glows written on a change, idle parts not called
const Finale := preload("res://scripts/chars/crane_finale.gd")
static var BOLTED: bool = not OS.get_cmdline_user_args().has("--no-post1102")
const Polish := preload("res://scripts/chars/crane_polish.gd")
const Spec := preload("res://scripts/chars/crane_spec.gd")
const K318 := preload("res://scripts/level/knock318/knock318.gd")   # knock318 (`--no-knock318`)
const A35 := preload("res://scripts/audio35.gd")   # audio35: the boss33 beats' sounds (`--no-audio35`: as before)
const B198 := preload("res://scripts/level/boss198/boss198.gd")   # boss198: slam lock cue, no rivet fan from off-screen (`--no-boss198`)
const B495 := preload("res://scripts/level/boss495/boss495.gd")   # boss495: attack variety, double slam, Overtime surge (`--no-boss495`)
const P39 := preload("res://scripts/systems/progress39.gd")   # ux39: JUMP! / GRIND! as big HUD words on touch screens
var NAME := "CRANE BOT"          # (from spec: these were consts before boss33)
var BOSS_HP := 200.0
const O1070 := preload("res://scripts/level/o1070/o1070.gd")     # o1070: his end, spread over a few frames
const F1043 := preload("res://scripts/level/f1043/f1043.gd")
const BOOM := 10.0
const JIB_Z := 1.4             # where the ripped-off jib sits on the turret (it reaches JIB_Z + BOOM)
const JIB_UP := 3.4            # jib height while idle in phase 2 (harmless, Vesk runs under it)
const JIB_DOWN := 1.15         # jib height while sweeping
const SWEEP_HIT_Y := 1.55      # Vesk's feet must be above this to clear the sweeping jib
const PULL_R := 12.0           # magnet reach for crates
const REPAIR_CELLS := [3, 3, 2]  # Breather: cells tossed at the phase change (Relaxed, Normal, Spicy)
static var no_repair: bool = OS.get_cmdline_user_args().has("--no-boss-repair")
static var no_sweep_grace: bool = OS.get_cmdline_user_args().has("--no-sweep-grace")
var sweep_hit_done := false     # Sweep grace: this sweep has already hit Vesk
## boss33: the level's data (crane_spec.gd). Set it before spawn() for another level (the Mk II); left null, spawn()
## takes Spec.default_spec() (level 1 with the boss33 flags applied).
var spec: RefCounted
var sweeps_done := 0            # sweeps since the rip (the first spec.teach_sweeps are teaching laps)
var sweep_teach := false        # this sweep is a teaching lap: slower, and it calls the jump
var jump_called := false
var stuck_n := 0                # grind windows so far (the GRIND! call shows on the first two)
var strain_snd: AudioStreamPlayer3D = null   # audio35: the strain loop while the jib is stuck
var pulse_n := 0
var stuck_beacon: Node3D

var combat: Node3D
var player: CharacterBody3D
var spawn_roller: Callable
var area := Rect2()

var hp := BOSS_HP
var dead := true
var state := "off"
var st_t := 0.0
var t := 0.0
var flash := 0.0
var jolt := 0.0           # cab recoil on hits (a damped spring, visual only)
var jolt_v := 0.0
var yaw := PI
var turn_yaw := 0.0
var pitch := 0.6
var mag := Vector3(0, 6, 0)
var lock := Vector3.ZERO
var sprays := 0
var last_attack := ""
var landed := false
var phase := 1
var pending_rip := false
var rip_from := Vector3.ZERO
var rip_stage := 0
var jib_h := JIB_UP
var sweep_dir := 1.0
var spin_v := 0.0
var swept := 0.0
var sweep_goal := TAU
var stun_t := 0.0
var rail_cd := 0.0
var restock_cd := 6.0
var said_slam := false
var force_next := ""           # debug: the next attack to pick
var intro_warn: Node3D

var turn := Node3D.new()
var boom := Node3D.new()
var tip := Node3D.new()
var cab: MeshInstance3D
var magnet := Node3D.new()
var cable := MeshInstance3D.new()
var warn := MeshInstance3D.new()
var warn_mat := StandardMaterial3D.new()
var eye_mat: StandardMaterial3D
var mag_mat: StandardMaterial3D
var cab_glow: StandardMaterial3D
var flash_mats: Array = []
var body := StaticBody3D.new()
var hitbox := StaticBody3D.new()
var stub := Node3D.new()       # the torn jib mount (smokes in phase 2)
var outriggers: Array = []
var rail: Dictionary = {}
var rail_path: Path3D
var rail_glow: StandardMaterial3D
const C272 := preload("res://scripts/level/cvd272/cvd272.gd")
var crates: Array = []
# Meshy skin (models/chars/crane_*.glb) over the old primitive build, which stays for hitboxes and pivots
const ScrapBurst := preload("res://scripts/chars/scrap_burst.gd")
var base_model: Node3D
var cab_model: Node3D
var mag_model: Node3D
var stacks: Array = []         # exhaust stack tops (smoke when damaged)
var skin_mats: Array = []      # livery materials for the scrap when it breaks
var cab_squash := 0.0
var lamp_mat: StandardMaterial3D
var smoke_t := 0.0
static var no_feel := OS.get_cmdline_user_args().has("--no-boss-feel")
const Device := preload("res://scripts/device.gd")
var rock := Vector2.ZERO        # big-hit stagger of the turret (x: pitch, y: roll), a spring
var rock_v := Vector2.ZERO
var fan_lines: Array = []       # rivet fan aim lines
var fan_mat: StandardMaterial3D
var fan_aim := Vector3.ZERO     # where the next volley goes (frozen for the last beat)
var quake_rings: Array = []     # { node, r, hit }
var quake_next := -1.0          # the second ring follows after this many seconds
var alarm_lights: Array = []
var hiccup_t := 0.0
static var no_lip := OS.get_cmdline_user_args().has("--no-arena-lip")
var lip: MultiMeshInstance3D    # glowing hazard lip round the arena rim while the fight is on
var lip_mat: StandardMaterial3D
var floor_y := 0.0              # arena floor height (the crane itself starts high up, dropping in)
var fin: Node3D                 # the finale kit (crane_finale.gd), null with --no-boss-mechanics
var stun_immune := 0.0          # after a stun the kit can't stun it again for a moment
var heal_left := 0.0            # how much Patch Drones may still mend (each call-in sets a budget)
var patch_by: Node3D = null     # a Patch Drone taped to it (enemy_patch.gd sets this)
var no_number_frame := -1       # combat skips its damage number this frame (the kit shows its own)
var pol: Node3D                 # the polish pass (crane_polish.gd), null with --no-boss-polish

func _m(c: Color, metal := 0.5, rough := 0.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.metallic = metal; m.roughness = rough
	m.emission_enabled = true; m.emission = Color(1, 0.9, 0.8); m.emission_energy_multiplier = 0.0
	flash_mats.append(m)
	return m

func _box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new(); bm.size = size
	var mi := MeshInstance3D.new(); mi.mesh = bm; mi.material_override = mat; mi.position = pos; mi.rotation = rot
	parent.add_child(mi); return mi

func _cyl(parent: Node3D, r: float, h: float, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var cm := CylinderMesh.new(); cm.top_radius = r; cm.bottom_radius = r; cm.height = h
	var mi := MeshInstance3D.new(); mi.mesh = cm; mi.material_override = mat; mi.position = pos; mi.rotation = rot
	parent.add_child(mi); return mi

func _ready() -> void:
	add_to_group("targets"); add_to_group("boss")
	var yellow := _m(Color(0.94, 0.7, 0.12), 0.45, 0.4)
	var red := _m(Color(0.6, 0.12, 0.16), 0.5, 0.4)
	var dark := StandardMaterial3D.new(); dark.albedo_color = Color(0.17, 0.19, 0.22); dark.metallic = 0.8; dark.roughness = 0.4
	var steel := StandardMaterial3D.new(); steel.albedo_color = Color(0.72, 0.76, 0.8); steel.metallic = 0.85; steel.roughness = 0.3
	var stripe := StandardMaterial3D.new(); stripe.albedo_color = Color(0.08, 0.08, 0.09); stripe.roughness = 0.6
	for s in [-1, 1]:
		_box(self, Vector3(0.95, 1.1, 5), dark, Vector3(1.6 * s, 0.55, 0))
		for i in range(-2, 3): _cyl(self, 0.38, 1.0, steel, Vector3(1.6 * s, 0.5, i * 0.95), Vector3(0, 0, PI / 2))
	_box(self, Vector3(2.6, 0.8, 4.2), yellow, Vector3(0, 1.2, 0))
	_box(self, Vector3(2.62, 0.18, 0.1), red, Vector3(0, 1.2, 2.12))
	for i in 4: _box(self, Vector3(0.3, 0.6, 0.02), stripe, Vector3(-0.9 + i * 0.6, 1.2, 2.13), Vector3(0, 0, 0.6))
	# outriggers (dropped in phase 2)
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var o := Node3D.new(); o.position = Vector3(c.x * 2.5, 0, c.y * 1.9); add_child(o)
		if preload("res://scripts/level/rig514/rig514.gd").ON: preload("res://scripts/level/rig514/rig514.gd").build(o, c.x)     # rig514: jacks instead of boxes
		else:
			_box(o, Vector3(0.35, 1.0, 0.35), yellow, Vector3(0, 0.7, 0))
			_box(o, Vector3(1.0, 0.18, 1.0), dark, Vector3(0, 0.1, 0))
			_box(o, Vector3(1.2, 0.25, 0.3), dark, Vector3(-c.x * 0.6, 1.1, 0))
		o.visible = false; outriggers.append(o)
	turn.position.y = 1.6; add_child(turn)
	if not no_feel: preload("res://scripts/chars/enemy122.gd").attach_boss(self, turn)     # enemy122: the turret rocks with the tracks
	_cyl(turn, 1.55, 0.35, dark, Vector3(0, 0.1, 0))
	cab = _box(turn, Vector3(2.4, 2.1, 2.3), yellow, Vector3(0, 1.35, 0.2))
	eye_mat = StandardMaterial3D.new(); eye_mat.albedo_color = Color.BLACK; eye_mat.emission_enabled = true; eye_mat.emission = Color(1, 0.16, 0.16); eye_mat.emission_energy_multiplier = 6
	_box(turn, Vector3(1.8, 0.42, 0.12), eye_mat, Vector3(0, 1.65, 1.37))
	var el := OmniLight3D.new(); el.light_color = Color(1, 0.2, 0.15); el.light_energy = 4; el.omni_range = 6; el.position = Vector3(0, 1.65, 1.8); turn.add_child(el)
	cab_glow = StandardMaterial3D.new(); cab_glow.albedo_color = Color.BLACK; cab_glow.emission_enabled = true; cab_glow.emission = Color(1, 0.5, 0.15); cab_glow.emission_energy_multiplier = 0.5
	_box(turn, Vector3(1.4, 0.4, 0.1), cab_glow, Vector3(0, 0.95, 1.37))   # rivet port: glows before the fan
	for s in [-1, 1]:
		var cm := CylinderMesh.new(); cm.top_radius = 0.0; cm.bottom_radius = 0.16; cm.height = 0.6
		var h := MeshInstance3D.new(); h.mesh = cm; h.material_override = red; h.position = Vector3(0.95 * s, 2.55, 0.5); h.rotation.z = -0.4 * s; turn.add_child(h)
	_box(turn, Vector3(2.6, 1.4, 1.2), dark, Vector3(0, 1.0, -1.7))
	_box(turn, Vector3(2.62, 0.2, 1.22), yellow, Vector3(0, 1.2, -1.7))
	# jib mount and the stub left when the jib is ripped off
	stub.position = Vector3(0, 2.5, 0.8); turn.add_child(stub)
	if preload("res://scripts/level/rig514/rig514.gd").ON: preload("res://scripts/level/rig514/rig514.gd").mount(stub)     # rig514: a hinge bracket
	else: _box(stub, Vector3(1.0, 0.5, 0.5), dark, Vector3.ZERO)
	boom.position = Vector3(0, 2.5, 0.8); turn.add_child(boom)
	for p in [Vector2(-0.35, -0.3), Vector2(0.35, -0.3), Vector2(-0.35, 0.3), Vector2(0.35, 0.3)]:
		_box(boom, Vector3(0.12, 0.12, BOOM), yellow, Vector3(p.x, p.y, BOOM / 2))
	for i in 10:
		var z := 0.5 + i * 0.95
		for y in [-0.3, 0.3]: _box(boom, Vector3(0.75, 0.06, 0.06), yellow, Vector3(0, y, z))
		for x in [-0.35, 0.35]: _box(boom, Vector3(0.06, 0.7, 0.06), yellow, Vector3(x, 0, z + 0.45), Vector3(0.55, 0, 0))
	tip.position = Vector3(0, -0.3, BOOM); boom.add_child(tip)
	_cyl(tip, 0.3, 0.3, dark, Vector3.ZERO, Vector3(0, 0, PI / 2))
	# magnet + cable + warning ring live in world space
	magnet.top_level = true; add_child(magnet)
	var mm := CylinderMesh.new(); mm.top_radius = 1.15; mm.bottom_radius = 1.25; mm.height = 0.5
	var mmi := MeshInstance3D.new(); mmi.mesh = mm; mmi.material_override = dark; magnet.add_child(mmi)
	mag_mat = StandardMaterial3D.new(); mag_mat.albedo_color = Color.BLACK; mag_mat.emission_enabled = true; mag_mat.emission = Color(1, 0.25, 0.19); mag_mat.emission_energy_multiplier = 3
	var tr := TorusMesh.new(); tr.inner_radius = 0.92; tr.outer_radius = 1.08
	var tri := MeshInstance3D.new(); tri.mesh = tr; tri.material_override = mag_mat; tri.position.y = -0.27; magnet.add_child(tri)
	preload("res://scripts/level/boss543/boss543.gd").hoop(tri)
	var cm2 := CylinderMesh.new(); cm2.top_radius = 0.035; cm2.bottom_radius = 0.035; cm2.height = 1.0
	cable.mesh = cm2; cable.material_override = dark; cable.top_level = true; add_child(cable)
	var rm := TorusMesh.new(); rm.inner_radius = 1.9; rm.outer_radius = 2.3; rm.rings = 48
	warn_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; warn_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	warn_mat.albedo_color = Color(1, 0.19, 0.12, 0.7); warn_mat.no_depth_test = false
	warn.mesh = rm; warn.material_override = warn_mat; warn.top_level = true; warn.scale = Vector3(1, 0.05, 1); add_child(warn)
	preload("res://scripts/level/aim519/aim519.gd").ring(warn, warn_mat, 1.9, 2.3)     # aim519: flat and round
	# collision: the body blocks Vesk; the cab is hittable
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = Vector3(4.2, 1.6, 4.4); cs.shape = sh; cs.position.y = 0.8
	body.add_child(cs); add_child(body)
	hitbox.collision_layer = 4; hitbox.collision_mask = 0
	var hcs := CollisionShape3D.new(); var hsh := BoxShape3D.new(); hsh.size = Vector3(2.6, 2.3, 2.5); hcs.shape = hsh
	hitbox.add_child(hcs); cab.add_child(hitbox)
	hitbox.add_to_group("targets_proxy")
	hitbox.set_meta("owner", self)
	_build_rail(steel)
	_skin()
	_hide()

## Swap the primitive body, cab and magnet for the Meshy models. The old meshes stay as hidden pivots
## (the cab box still carries the hitbox and center()); the eye and the rivet port keep their materials.
func _skin() -> void:
	if not ResourceLoader.exists("res://models/chars/crane_cab.glb"): return
	for n in get_children():
		if n is MeshInstance3D and n != cable and n != warn: (n as MeshInstance3D).visible = false
	for n in turn.get_children():
		if n is MeshInstance3D: (n as MeshInstance3D).visible = false
	for n in magnet.get_children():
		if n is MeshInstance3D and (n as MeshInstance3D).material_override != mag_mat: (n as MeshInstance3D).visible = false
	preload("res://scripts/level/g753/g753.gd").warm()     # g753: any part of his shell the level load could not finish
	base_model = _skin_model("res://models/chars/crane_base.glb", self, Vector3.ZERO, Vector3(1.15, 0.7, 0.9))
	cab_model = _skin_model("res://models/chars/crane_cab.glb", turn, Vector3(0, -0.02, -0.25), Vector3.ONE * 1.25)
	mag_model = _skin_model("res://models/chars/crane_magnet.glb", magnet, Vector3(0, 0.72, 0), Vector3.ONE * 1.0)
	if ResourceLoader.exists("res://models/chars/crane_boom.glb"):
		for n in boom.get_children():
			if n is MeshInstance3D: (n as MeshInstance3D).visible = false
		for n in tip.get_children():
			if n is MeshInstance3D: (n as MeshInstance3D).visible = false
		_skin_model("res://models/chars/crane_boom.glb", boom, Vector3.ZERO, Vector3.ONE)
	# the angry visor (eye_mat) and the rivet port (cab_glow) as overlays on the new cab
	preload("res://scripts/level/eye509/eye509.gd").visor(eye_mat)     # eye509: rows of lamps, not one blown-out bar
	for sx in [-1.0, 1.0]:
		var e := _box(turn, Vector3(0.62, 0.2, 0.08), eye_mat, Vector3(0.31 * sx, 1.93, 1.4), Vector3(0, 0, 0.2 * sx))
		preload("res://scripts/level/boss543/boss543.gd").frame(e)
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var port := _box(turn, Vector3(1.0, 0.22, 0.06), cab_glow, Vector3(0, 1.28, 1.44))
	preload("res://scripts/level/boss543/boss543.gd").frame(port, 6)
	port.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# roof warning lamps: they flash on every attack wind-up and never stop in phase 2
	lamp_mat = StandardMaterial3D.new(); lamp_mat.albedo_color = Color(1, 0.2, 0.1); lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1, 0.15, 0.08); lamp_mat.emission_energy_multiplier = 0.5
	for sx in [-1.0, 1.0]:
		var lm := SphereMesh.new(); lm.radius = 0.1; lm.height = 0.2
		var l := MeshInstance3D.new(); l.mesh = lm; l.material_override = lamp_mat; l.position = Vector3(0.66 * sx, 2.66, 0.81)
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; turn.add_child(l)
		preload("res://scripts/level/boss543/boss543.gd").lamp(l)
	for sx in [-1.0, 1.0]:
		var st := Node3D.new(); st.position = Vector3(0.41 * sx, 3.15, -1.1); turn.add_child(st); stacks.append(st)

func _skin_model(path: String, parent: Node3D, pos: Vector3, scl: Vector3) -> Node3D:
	var m: Node3D = load(path).instantiate()
	parent.add_child(m); m.position = pos; m.scale = scl
	var coats := {}     # o624: a material's instance id -> his one copy of it (the jib's 140 pieces share 5; they always flash together)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for i in g.mesh.get_surface_count():
			var src := g.get_active_material(i)
			if src is StandardMaterial3D:
				if skin_mats.size() < 4: skin_mats.append(src)
				if coats.has(src.get_instance_id()): g.set_surface_override_material(i, coats[src.get_instance_id()]); continue
				var c := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
				c.emission_enabled = true; c.emission = Color(1, 0.9, 0.8); c.emission_energy_multiplier = 0.0
				preload("res://scripts/level/metal507/metal507.gd").wear(c, 0.8)     # metal507: the jib
				g.set_surface_override_material(i, c); flash_mats.append(c)
				if preload("res://scripts/level/o624/o624.gd").ON: coats[src.get_instance_id()] = c
	return m

## Damage states: the stacks smoke below 2/3 health, the cab sparks and both stacks belch below 1/3,
## and it catches fire when nearly done. Also the cab "inhales" before a rivet fan.
func _damage_fx(dt: float) -> void:
	if cab_model:
		cab_squash = lerpf(cab_squash, 1.0 if (state == "spray" and st_t > 0.0 and st_t < 0.8) else 0.0, 1.0 - exp(-10.0 * dt))
		var k := cab_squash * (0.5 + 0.5 * sin(t * 30.0))
		cab_model.scale = Vector3.ONE * 1.25 * Vector3(1.0 + k * 0.05, 1.0 - k * 0.04, 1.0 + k * 0.05)
		# engine idle: the cab chugs on its turret
		cab_model.position.y = -0.02 + absf(sin(t * 9.0)) * 0.025
		# hits rock the cab back on its turret and it wobbles upright again
		jolt_v += (-jolt * 140.0 - jolt_v * 9.0) * dt
		jolt += jolt_v * dt
		cab_model.rotation.x = jolt * 0.12
	if not no_feel:
		rock_v += (-rock * 120.0 - rock_v * 8.0) * dt
		rock += rock_v * dt
		turn.rotation.x = rock.x * 0.08; turn.rotation.z = rock.y * 0.08
		for i in alarm_lights.size():
			var l: OmniLight3D = alarm_lights[i]
			# (flashing lights reduced in settings: a slow, dimmer swell instead of the sweep)
			if is_instance_valid(l): l.light_energy = (0.6 + 0.4 * sin(t * 1.6 + i * PI * 0.5)) * 1.1 if Game.reduce_flash else maxf(0.0, sin(t * 5.0 + i * PI * 0.5)) * 2.5
	if lamp_mat:
		var alarm := phase == 2 or state in ["slam", "spray", "sweep_wind", "sweep", "crew", "stunned", "dying", "rip", "quake_wind"]
		if alarm and Game.reduce_flash: Game.glow(lamp_mat, 2.5 + 1.5 * sin(t * 2.4))
		else: Game.glow(lamp_mat, ((9.0 if fmod(t, 0.36) < 0.18 else 1.0) if alarm else 0.6))
	if state in ["off", "intro"] or stacks.is_empty(): return
	# slam tell: the magnet crackles and its coil arcs while it charges over Vesk
	if state == "slam" and randf() < dt * (14.0 if st_t < 0.6 else 6.0):
		var a := randf() * TAU
		FX.sparks(magnet.global_position + Vector3(cos(a) * 1.2, -0.3, sin(a) * 1.2), Color(1, 0.45, 0.3), 5, 3.5)
	var f := hp / BOSS_HP
	smoke_t -= dt
	if f >= 0.66 and smoke_t <= 0.0:
		smoke_t = randf_range(1.2, 2.0)     # healthy: a diesel puff now and then
		FX.smoke_trail((stacks.pick_random() as Node3D).global_position, 0.5)
	elif f < 0.66 and smoke_t <= 0.0:
		smoke_t = 0.35 if f > 0.33 else 0.16
		var st: Node3D = stacks[0] if f > 0.33 else stacks.pick_random()
		FX.smoke_trail(st.global_position, 1.0 if f > 0.33 else 1.5)
		if f < 0.33 and randf() < 0.4:
			FX.sparks(center() + Vector3(randf_range(-1, 1), randf_range(-0.3, 0.8), randf_range(-1, 1)), Color(1, 0.75, 0.35), 6, 4.0)
		if f < 0.15 and randf() < 0.5:
			FX.explosion(center() + Vector3(randf_range(-1, 1), 0.6, randf_range(-1, 1)), 0.25)

## The track rail: from the ground behind the crane, along the right-hand track and up to the cab roof.
func _build_rail(steel: Material) -> void:
	rail_path = Path3D.new(); add_child(rail_path)
	var curve := Curve3D.new(); curve.bake_interval = 0.2
	var pts := [Vector3(2.1, 0.32, -7.2), Vector3(2.0, 0.6, -5.2), Vector3(1.75, 1.35, -3.1), Vector3(1.4, 2.3, -1.7),
		Vector3(0.8, 3.4, -0.7), Vector3(0.0, 4.25, 0.15)]
	for p in pts: curve.add_point(p)
	for i in curve.point_count:
		var prev: Vector3 = curve.get_point_position(maxi(i - 1, 0))
		var nxt: Vector3 = curve.get_point_position(mini(i + 1, curve.point_count - 1))
		curve.set_point_in(i, -(nxt - prev) / 6.0); curve.set_point_out(i, (nxt - prev) / 6.0)
	rail_path.curve = curve
	var tube := CSGPolygon3D.new(); tube.mode = CSGPolygon3D.MODE_PATH; tube.path_node = NodePath("..")
	var poly := PackedVector2Array()
	var ns := R507.sides()
	for k in ns: poly.append(Vector2(cos(k * TAU / ns), sin(k * TAU / ns)) * 0.13)
	tube.polygon = poly; tube.path_interval_type = CSGPolygon3D.PATH_INTERVAL_DISTANCE; tube.path_interval = 0.4
	tube.path_rotation = CSGPolygon3D.PATH_ROTATION_PATH_FOLLOW; tube.smooth_faces = true; tube.material = steel; tube.path_local = true
	rail_path.add_child(tube)
	rail_glow = StandardMaterial3D.new(); rail_glow.albedo_color = Color.BLACK; rail_glow.emission_enabled = true
	rail_glow.emission = Color(1.0, 0.19, 0.19); rail_glow.emission_energy_multiplier = 3.0
	var gt := CSGPolygon3D.new(); gt.mode = CSGPolygon3D.MODE_PATH; gt.path_node = NodePath("..")
	var gp := PackedVector2Array()
	for k in 6: gp.append(Vector2(cos(k * TAU / 6), sin(k * TAU / 6)) * 0.07 + Vector2(0, -0.17))
	gt.polygon = gp; gt.path_interval_type = CSGPolygon3D.PATH_INTERVAL_DISTANCE; gt.path_interval = 0.4
	gt.path_rotation = CSGPolygon3D.PATH_ROTATION_PATH_FOLLOW; gt.material = rail_glow; gt.path_local = true
	rail_path.add_child(gt)
	R507.fit(rail_path, curve)
	# struts holding the rail onto the track
	for u in [0.2, 0.42, 0.62]:
		var p := curve.sample_baked(curve.get_baked_length() * u)
		_box(rail_path, Vector3(0.12, maxf(0.2, p.y - 0.3), 0.12), steel, Vector3(p.x, p.y * 0.5 - 0.1, p.z))
	rail = { curve = curve, path = rail_path, locked = true, glow = rail_glow, length = curve.get_baked_length(), boss_rail = true }

func _rail_on(on: bool) -> void:
	var lv: Node = Game.level
	if lv == null or not ("rails" in lv): return
	var has: bool = lv.rails.has(rail)
	if on and not has: lv.rails.append(rail)
	elif not on and has:
		if player and player.get("riding") and player.get("rail") == rail: player.riding = false
		lv.rails.erase(rail)

func _rail_lock(locked: bool) -> void:
	rail.locked = locked
	rail_glow.emission = Color(1.0, 0.19, 0.19) if locked else Color(1.0, 0.7, 0.23)
	if Game.calm(): Game.glow_to(rail_glow, C272.lock_e() if locked else 5.0)   # cvd272: locked glows low
	else: rail_glow.emission_energy_multiplier = C272.lock_e() if locked else 7.0

func _hide() -> void:
	_clear_quakes(); _alarm_off(); _fan_hide()
	if lip: lip.visible = false
	visible = false; magnet.visible = false; cable.visible = false; warn.visible = false
	dead = true; state = "off"
	body.process_mode = Node.PROCESS_MODE_DISABLED; hitbox.process_mode = Node.PROCESS_MODE_DISABLED
	_rail_on(false)
	if fin and is_instance_valid(fin): fin.cleanup(); fin.queue_free()
	fin = null
	if pol and is_instance_valid(pol): pol.retire()     # (eases its camera beat home, then frees itself)
	pol = null

func spawn(pos: Vector3, area_: Rect2) -> void:
	if spec == null: spec = Spec.default_spec()
	NAME = spec.name; BOSS_HP = spec.hp
	sweeps_done = 0; sweep_teach = false; stuck_n = 0
	for k in ["b495_hist", "b495_pair", "b495_last"]: if has_meta(k): remove_meta(k)   # boss495: a fresh fight
	area = area_; floor_y = pos.y
	position = Vector3(pos.x, 24, pos.z)
	state = "intro"; st_t = 4.2; t = 0; flash = 0; yaw = PI; turn_yaw = PI; pitch = 0.2; sprays = 0; last_attack = ""
	hp = BOSS_HP; dead = false; landed = false; phase = 1; pending_rip = false; stun_t = 0.0; jib_h = JIB_UP
	visible = true; magnet.visible = true; cable.visible = true
	boom.position = Vector3(0, 2.5, 0.8); boom.scale = Vector3.ONE; boom.rotation = Vector3.ZERO
	for o in outriggers: o.visible = false
	rotation = Vector3(0, yaw, 0)
	rail_path.visible = false; _rail_lock(true)
	body.process_mode = Node.PROCESS_MODE_INHERIT; hitbox.process_mode = Node.PROCESS_MODE_INHERIT
	eye_mat.emission = spec.eye_col
	intro_warn = FX.warn_ring(Vector3(pos.x, 0, pos.z), 3.6, 1.9, Color(1, 0.3, 0.15))
	if not no_lip: _build_lip.call_deferred()
	Snd.at("crane_warn", Vector3(pos.x, 2, pos.z), 2, 0.0)
	_spawn_crates()
	stun_immune = 0.0; heal_left = 0.0
	if fin and is_instance_valid(fin): fin.cleanup(); fin.queue_free()
	fin = null
	if not Finale.off() and area.size.x > 0.0:
		fin = Finale.new(); get_parent().add_child(fin); fin.setup(self)
	if pol and is_instance_valid(pol): pol.cleanup(); pol.queue_free()
	pol = null
	if not Polish.off():
		pol = Polish.new(); get_parent().add_child(pol); pol.setup(self)

func _spawn_crates() -> void:
	for c in crates: if is_instance_valid(c): c.queue_free()
	crates.clear()
	if area.size.x <= 0.0: return
	var c := area.get_center()
	for o in [Vector2(-6, 3), Vector2(6, 3), Vector2(-13, -2), Vector2(13, -2), Vector2(-5, 9), Vector2(5, 9)]:
		_add_crate(Vector3(c.x + o.x, position.y if position.y < 5 else 0.0, c.y + o.y), false)

func _add_crate(p: Vector3, drop: bool) -> void:
	var k: AnimatableBody3D = MagnetCrate.new()
	k.player = player; k.combat = combat
	get_parent().add_child(k)
	k.global_position = p
	if drop: k.drop_in(p)
	crates.append(k)

func center() -> Vector3:
	return cab.global_position

func damage(amount: float, _point: Vector3, _dir: Vector3) -> bool:
	if pol and not dead and state == "rip": pol.on_busy_hit(_point)
	if dead or state in ["off", "intro", "rip", "dying"]: return false
	Game.bot_hit.emit(self, amount)
	var a := amount
	if fin: a = fin.on_damage(amount, _point)
	a = B495.guard(self, a, _point)   # boss495
	var mult := 1.5 if stun_t > 0.0 else 1.0
	var k := _hurt(a * mult)
	if pol and not k: pol.on_hit(a * mult, _point, mult)
	return k

func kind() -> String:
	return "crane"

## Patch Drone repair (enemy_patch.gd calls this while taped on): the crane mends from the call-in's budget,
## never past half health.
func patch_heal(n: float) -> void:
	if dead or state in ["dying", "off"] or heal_left <= 0.0: return
	var h := minf(minf(heal_left, BOSS_HP * 0.5 - hp), n * [2.6, 3.6, 4.6][clampi(Game.difficulty, 0, 2)])
	if h <= 0.0: return
	hp += h; heal_left -= h
	if fin: fin.stats["hp mended"] = float(fin.stats.get("hp mended", 0.0)) + h
	Game.boss_health.emit(NAME, maxf(0.0, hp / BOSS_HP))

## A stun from the finale kit (snagged, crushed, shorted...): whatever it was doing stops, it sags and sparks
## and takes extra damage. A short immunity follows each stun. Returns false if it can't be stunned now.
func kit_stun(secs: float, text: String, col: Color) -> bool:
	if dead or state in ["off", "intro", "rip", "dying", "overtime"] or pending_rip: return false
	if stun_immune > 0.0 or state == "stunned":
		if text != "" and combat: combat.float_text(center() + Vector3(0, 2.2, 0), text, col, 44)
		return false
	warn.visible = false; _fan_hide(); sprays = 0
	Game.glow_to(cab_glow, 0.5)
	for c in crates: c.charge = 0.0
	rotation.x = 0.0
	state = "stunned"; stun_t = maxf(stun_t, secs)
	FX.sparks(center(), Color(1, 0.85, 0.5), 18, 6.0)
	Snd.at("crane_stun", center(), 2, 0.05)
	rock_v += Vector2(-2.0, randf_range(-1.5, 1.5))
	if text != "" and combat: combat.float_text(center() + Vector3(0, 2.2, 0), text, col, 52)
	return true

func _hurt(amount: float) -> bool:
	hp -= amount; flash = 1.0; preload("res://scripts/level/flash503/flash503.gd").hit(self)     # flash503
	jolt_v -= minf(2.2, 0.6 + amount * 0.25) * preload("res://scripts/level/flinch403/flinch403.gd").boss_k()   # flinch403: a recoil you can see (visual only)
	if amount >= 3.0: Snd.at("chars_crane_hurt", center(), 0, 0.1, 0.8)
	if amount >= 3.0 and not no_feel and state not in ["dying", "rip"]: _big_hit(amount)
	if phase == 1 and hp <= BOSS_HP * spec.rip_at:
		hp = BOSS_HP * spec.rip_at; pending_rip = true     # phase 2 always plays
	Game.boss_health.emit(NAME, maxf(0.0, hp / BOSS_HP))
	if hp <= 0.0:
		hp = 0.0; _start_dying()
		return true
	return false

## A big hit: the turret rocks on its ring, bolts and panels pop off, the frame freezes a moment. A heavy
## blow while the rivet port is still charging jams the volley.
func _big_hit(amount: float) -> void:
	var a := randf() * TAU
	var k := clampf(amount / 10.0, 0.35, 1.2)
	rock_v += Vector2(cos(a), sin(a)) * 2.2 * k + Vector2(-1.2 * k, 0)
	FX.stop(clampf(0.03 + amount * 0.006, 0.04, 0.12))
	FX.shake(0.4 + k * 0.6)
	var c := center() + Vector3(0, 0.6, 0)
	FX.sparks(c, Color(1, 0.85, 0.5), int(10 + 10 * k), 6.0)
	ScrapBurst.burst(get_parent(), c, 0.9, G931.paint(self, skin_mats), int(clampf(amount * 0.6, 3, 8)))
	Snd.at("boss_armor_clang", c, -2.0 + k * 2.0, 0.1, 0.08)
	if amount >= 6.0 and state == "spray" and st_t > 0.15:
		state = "idle"; st_t = 1.1; sprays = 0
		Game.glow_to(cab_glow, 0.5); _fan_hide()
		FX.explosion(center() + Vector3(sin(turn_yaw) * 1.4, -0.1, cos(turn_yaw) * 1.4), 0.5)
		if combat: combat.float_text(center() + Vector3(0, 2.0, 0), "JAMMED!", Color(1, 0.8, 0.35), 52)
		Snd.at("crane_stun", center(), -2, 0.1)
		Snd.at("crane_jam_sputter", center(), 0, 0.05, 0.3)

## The rivet fan's aim lines (one per rivet), built once.
func _fan_build() -> void:
	fan_mat = StandardMaterial3D.new(); fan_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fan_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; fan_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fan_mat.albedo_color = Color(1, 0.3, 0.1, 0.4)
	var cm := CylinderMesh.new(); cm.top_radius = 0.025; cm.bottom_radius = 0.025; cm.height = 1.0; cm.radial_segments = 6; cm.rings = 1
	for i in 7:
		var mi := MeshInstance3D.new(); mi.mesh = cm; mi.material_override = fan_mat; mi.top_level = true
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visible = false
		add_child(mi); fan_lines.append(mi)
		preload("res://scripts/level/aim519/aim519.gd").line(mi)     # aim519: a smooth beam

func _fan_hide() -> void:
	for l in fan_lines: (l as Node3D).visible = false

## Where the fan's rivets go: n points spread round the aim, as the volley fires them.
func _fan_targets(from: Vector3, to: Vector3) -> Array:
	var base := atan2(to.x - from.x, to.z - from.z)
	var n: int = spec.fan_n[1] if (phase == 2) else spec.fan_n[0]
	var spread := 1.0 if (phase == 2) else 0.8
	var dist := Vector2(to.x - from.x, to.z - from.z).length()
	var out: Array = []
	for i in n:
		var a := base + (float(i) / (n - 1) - 0.5) * spread
		out.append(Vector3(from.x + sin(a) * dist, to.y, from.z + cos(a) * dist))
	return out

func _fan_tell(from: Vector3, charge: float, locked: bool) -> void:
	if fan_lines.is_empty(): _fan_build()
	var tg := _fan_targets(from, fan_aim)
	for i in fan_lines.size():
		var l: MeshInstance3D = fan_lines[i]
		if i >= tg.size(): l.visible = false; continue
		var d: Vector3 = (tg[i] as Vector3) - from
		var ln := d.length()
		if ln < 0.2: l.visible = false; continue
		l.visible = true
		var w := 1.0 + charge * 1.5
		l.global_transform = preload("res://scripts/level/boss449/boss449.gd").fan_xf(d, ln, w, from)   # boss449: the line runs cab to target (was a mid-lane stub)
	fan_mat.albedo_color = Color(1, 0.85, 0.5, 0.85) if locked else Color(1, 0.3, 0.1, 0.2 + charge * 0.4)
	for l in fan_lines: preload("res://scripts/level/aim519/aim519.gd").tint(l, fan_mat)

## Quake rings: expanding shockwaves along the ground. Vesk has to be in the air as one passes him.
## The quake ring's torus and material are built once and shared (a fresh 64-ring torus per ring was a
## mesh build mid-fight); each ring fades with its own GeometryInstance3D.transparency instead.
static var _quake_res: Array = []
static func quake_ring_res() -> Array:
	if _quake_res.is_empty():
		var tm := TorusMesh.new(); tm.inner_radius = 0.86; tm.outer_radius = 1.0; tm.rings = 64; tm.ring_segments = 6
		var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(1, 0.55, 0.2, 0.9)
		if preload("res://scripts/level/wave513/wave513.gd").ON: preload("res://scripts/level/wave513/wave513.gd").dress(m)     # wave513: a low wave, same radius
		_quake_res = [preload("res://scripts/level/wave513/wave513.gd").mesh(0.3, 0.5) if preload("res://scripts/level/wave513/wave513.gd").ON else tm, m]
	return _quake_res

func _quake_ring() -> void:
	var res := quake_ring_res()
	var mi := MeshInstance3D.new(); mi.mesh = res[0]; mi.material_override = res[1]; mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi); mi.global_position = Vector3(position.x, position.y + 0.15, position.z)
	quake_rings.append({ node = mi, r = 2.6, hit = false })
	FX.ring(position + Vector3(0, 0.1, 0), Color(1, 0.6, 0.3), 1.6)
	Snd.at("crane_slam", position, 2, 0.1)

func _tick_quakes(dt: float) -> void:
	if quake_next > 0.0:
		quake_next -= dt
		if quake_next <= 0.0: _quake_ring()
	if quake_rings.is_empty(): return
	var p := player.global_position
	var dist := Vector2(p.x - position.x, p.z - position.z).length()
	for q in quake_rings.duplicate():
		q.r += 8.0 * dt
		var r: float = q.r
		var n: MeshInstance3D = q.node
		n.scale = Vector3(r, 0.35 + 0.2 * sin(r), r)
		n.transparency = 1.0 - clampf(1.2 - r / 18.0, 0.0, 0.9) / 0.9
		if randf() < (0.25 if Device.phone() else 0.6):   # dust along the ring: a new particle system each, so phones get fewer
			var a := randf() * TAU
			FX.puff(Vector3(position.x + cos(a) * r, position.y + 0.2, position.z + sin(a) * r), Color(0.85, 0.75, 0.6))
		if not q.hit and absf(dist - r) < 0.6 and p.y - position.y < 0.55 and combat.invuln <= 0.0:
			q.hit = true
			combat.hurt_player(1, position)
			var out := Vector3(p.x - position.x, 0, p.z - position.z).normalized()
			player.velocity += K318.push(player, out * 0.8 + Vector3(0, 5.0, 0), "slam")
		if r > 18.0:
			n.queue_free(); quake_rings.erase(q)

func _clear_quakes() -> void:
	for q in quake_rings: if is_instance_valid(q.node): q.node.queue_free()
	quake_rings.clear(); quake_next = -1.0

## Phase 2: red alarm lights strobe round the arena (two on light devices).
func _alarm_on() -> void:
	if area.size.x <= 0.0 or not alarm_lights.is_empty(): return
	var c := area.get_center(); var h := area.size * 0.5 - Vector2(3, 3)
	var spots := [Vector2(-h.x, -h.y), Vector2(h.x, h.y)] if Device.lite() else [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(-h.x, h.y), Vector2(h.x, h.y)]
	for o in spots:
		var l := OmniLight3D.new(); l.light_color = Color(1, 0.18, 0.1); l.omni_range = 14.0; l.light_energy = 0.0
		l.shadow_enabled = false
		get_parent().add_child(l); l.global_position = Vector3(c.x + o.x, position.y + 5.0, c.y + o.y)
		alarm_lights.append(l)

func _alarm_off() -> void:
	for l in alarm_lights: if is_instance_valid(l): l.queue_free()
	alarm_lights.clear()

## The arena rim during the fight: a glowing hazard lip along the railings (not across the gate, where the
## floor carries on) and a soft push back in, so circle-strafing or a shockwave hop doesn't carry Vesk over
## the rail by accident. A dash (or a rail ride) goes straight through it: leaving on purpose still works.
## `--no-arena-lip` turns it off.
func _rim_open(p: Vector3, n: Vector2) -> bool:
	# the lip only belongs where a low railing is all that stands between Vesk and the drop: a ray at knee
	# height hits it but one at head height clears it. Gates, walls and open walkways are left alone.
	var sp := get_world_3d().direct_space_state
	var d := Vector3(n.x, 0, n.y) * 2.6
	var lo := PhysicsRayQueryParameters3D.create(Vector3(p.x, floor_y + 0.5, p.z), Vector3(p.x, floor_y + 0.5, p.z) + d)
	lo.collision_mask = 1
	if sp.intersect_ray(lo).is_empty(): return true
	var hi := PhysicsRayQueryParameters3D.create(Vector3(p.x, floor_y + 1.7, p.z), Vector3(p.x, floor_y + 1.7, p.z) + d)
	hi.collision_mask = 1
	return not sp.intersect_ray(hi).is_empty()

func _build_lip() -> void:
	if area.size.x <= 0.0 or not is_inside_tree(): return
	if lip == null:
		lip_mat = StandardMaterial3D.new(); lip_mat.albedo_color = Color(0.2, 0.12, 0.05)
		lip_mat.emission_enabled = true; lip_mat.emission = Color(1, 0.55, 0.15); lip_mat.emission_energy_multiplier = 2.0
		var bm := BoxMesh.new(); bm.size = Vector3(1.8, 0.1, 0.3)
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = bm
		lip = MultiMeshInstance3D.new(); lip.multimesh = mm; lip.material_override = lip_mat
		lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; lip.top_level = true
		add_child(lip)
		preload("res://scripts/level/lip520/lip520.gd").lamps(lip, lip_mat)     # lip520: trays with a glass strip
	var xfs: Array = []
	var r := area
	var sides := [[Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(0, -1)],
		[Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y), Vector2(0, 1)],
		[Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y), Vector2(-1, 0)],
		[Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), Vector2(1, 0)]]
	for sd in sides:
		var a: Vector2 = sd[0]; var b: Vector2 = sd[1]; var n: Vector2 = sd[2]
		var steps := int(a.distance_to(b) / 2.0)
		for i in steps:
			var u := (i + 0.5) / steps
			var pt := a.lerp(b, u) - n * 0.45
			var p3 := Vector3(pt.x, floor_y + 0.05, pt.y)
			if _rim_open(p3, n): continue
			var yaw_ := 0.0 if n.y != 0.0 else PI / 2
			xfs.append(Transform3D(Basis(Vector3.UP, yaw_), p3))
	if Engine.has_meta("et_log"): print("[enemy-test] arena lip: %d segments" % xfs.size())
	lip.multimesh.instance_count = xfs.size()
	for i in xfs.size(): lip.multimesh.set_instance_transform(i, xfs[i])
	lip.global_transform = Transform3D.IDENTITY
	lip.visible = true

func _arena_lip(dt: float) -> void:
	if no_lip or area.size.x <= 0.0: return
	if lip and lip_mat: lip_mat.emission_energy_multiplier = 1.6 + sin(t * 4.0) * 0.8
	var p := player.global_position
	if absf(p.y - floor_y) > 5.0 or player.get("riding") == true or float(player.get("since_dash")) < 0.4: return
	var inner := area.grow(-1.8)
	if inner.has_point(Vector2(p.x, p.z)): return
	var n := Vector2.ZERO
	if p.x < inner.position.x: n.x = -1.0
	elif p.x > inner.end.x: n.x = 1.0
	if p.z < inner.position.y: n.y = -1.0
	elif p.z > inner.end.y: n.y = 1.0
	n = n.normalized()
	if not area.has_point(Vector2(p.x, p.z)) or _rim_open(p, n): return
	# outward speed bleeds away and a gentle push brings him back off the rail
	var v := Vector2(player.velocity.x, player.velocity.z)
	var out := v.dot(n)
	if out > 0.0: v -= n * out * (1.0 - exp(-14.0 * dt))
	var depth := clampf((Vector2(p.x, p.z) - Vector2(clampf(p.x, inner.position.x, inner.end.x), clampf(p.z, inner.position.y, inner.end.y))).length() / 1.8, 0.0, 1.0)
	v -= n * depth * 6.0 * dt
	player.velocity.x = v.x; player.velocity.z = v.y

## Kept for older callers.
func crew_down() -> void:
	pass

func _bots_in_arena() -> int:
	var n := 0
	for b in get_tree().get_nodes_in_group("bots"):
		if not b.dead and (area.size.x <= 0.0 or area.has_point(Vector2(b.global_position.x, b.global_position.z))): n += 1
	return n

func _physics_process(dt: float) -> void:
	if state == "off": return
	t += dt; st_t -= dt
	flash = maxf(0.0, flash - dt * 7.0)
	stun_t = maxf(0.0, stun_t - dt)
	stun_immune = maxf(0.0, stun_immune - dt)
	var hg: float = preload("res://scripts/level/a11y217/a11y217.gd").hit_glow(self, flash * preload("res://scripts/level/flash503/flash503.gd").peak(1.5), dt)   # a11y217: soft under reduced flashing
	if hg <= 0.0: preload("res://scripts/level/flash503/flash503.gd").clear(self, Color(1, 0.9, 0.8))     # flash503
	var fe := hg + (0.12 + sin(t * (4.0 if preload("res://scripts/level/a11y217/a11y217.gd").on() else 25.0)) * 0.1 if stun_t > 0.0 else 0.0)
	for m in flash_mats:
		if not O696.ON or m.emission_energy_multiplier != fe: m.emission_energy_multiplier = fe
	var gone := not O696.ON
	for c in crates:
		if not is_instance_valid(c) or c.dead: gone = true; break
	if gone: crates = crates.filter(func(c): return is_instance_valid(c) and not c.dead)
	var hero := player.global_position
	var hero_flat := Vector3(hero.x, 0, hero.z)
	var to_hero := hero_flat - Vector3(position.x, 0, position.z)
	var hd := to_hero.length()
	var angry := hp < BOSS_HP * 0.25
	var speed := 1.35 if phase == 2 else 1.0
	if pending_rip and state not in ["intro", "rip", "dying"]: _start_rip()
	if stuck_glow and state != "jib_stuck": _stuck_end()     # (a kit stun, Overtime or the end cut the window short)
	if strain_snd != null and state != "jib_stuck": _strain_off()
	if pol:
		pol.tick(dt)
		if spec.live_deck and pol.want_overtime() and B495.roar_ok(self) and state not in ["intro", "rip", "dying", "stunned", "deck", "overtime"] and not Game.input_locked: pol.start_overtime()
	if not Game.input_locked: _tick_quakes(dt)
	if fin and state not in ["intro", "dying"] and not Game.input_locked: fin.tick(dt)
	match state:
		"intro": _intro(dt, to_hero)
		"dying":
			if _dying(dt): return
		"rip": _rip(dt, to_hero)
		_:
			if Game.input_locked: return
			_fight(dt, hero, hero_flat, to_hero, hd, speed, angry)
			_arena_lip(dt)
	_damage_fx(dt)
	_pose(dt, hero)
	G931.hold_jib(self)

# ---------- intro: drop out of the sky, roar ----------
func _intro(dt: float, to_hero: Vector3) -> void:
	if st_t > 3.0:
		pitch = 0.2
	elif not landed:
		position.y = maxf(0.0, position.y - dt * 34.0)
		if position.y == 0.0:
			landed = true
			FX.explosion(position + Vector3(0, 0.3, 0), 1.6); FX.ring(position + Vector3(0, 0.1, 0), Color(1, 0.6, 0.3), 2.2)
			FX.shake(1.6); Snd.at("crane_slam", position, 6)
			var d := player.global_position - position
			if Vector2(d.x, d.z).length() < 4.6 and d.y < 2.0: combat.hurt_player(1, position)
			Game.boss_health.emit(NAME, 1.0)
	else:
		# roar: boom up, eye flare, horn
		var k := clampf((3.0 - st_t) / 3.0, 0, 1)
		pitch = 0.2 + sin(k * PI) * 0.9
		turn_yaw += angle_difference(turn_yaw, atan2(to_hero.x, to_hero.z)) * (1.0 - exp(-2.0 * dt))
		if st_t < 2.2 and st_t + dt >= 2.2: Snd.at("crane_warn", center(), 4, 0.0); FX.shake(0.5); Snd.at("chars_crane_roar", center(), 4, 0.0)
		if st_t < 1.6 and st_t + dt >= 1.6: Snd.at("crane_move", position, 0)
		Game.glow(eye_mat, 6.0 + sin(k * PI) * 14.0)
	if st_t <= 0.0:
		state = "idle"; st_t = 0.8

# ---------- the fight ----------
func _fight(dt: float, hero: Vector3, hero_flat: Vector3, to_hero: Vector3, hd: float, speed: float, angry: bool) -> void:
	rail_cd -= dt
	if phase == 2 and rail.locked and rail_cd <= 0.0 and state != "stunned":
		_rail_lock(false); Snd.at("rail_unlock", position, -2)
	# phase 1: drive to keep a comfortable distance
	if phase == 1 and (state == "idle" or state == "spray"):
		var want := 1.0 if hd > 11.0 else (-1.0 if hd < 7.0 else 0.0)
		if want != 0.0:
			position += to_hero.normalized() * want * 1.6 * speed * dt
			yaw += angle_difference(yaw, atan2(to_hero.x, to_hero.z) + (PI if want < 0 else 0.0)) * (1.0 - exp(-1.5 * dt))
			if randf() < dt * 2.0: Snd.at("crane_move", position, -8, 0.1, 0.8)
	if area.size.x > 0:
		position.x = clampf(position.x, area.position.x + 3, area.end.x - 3)
		position.z = clampf(position.z, area.position.y + 3, area.end.y - 3)
	if fin and phase == 1: position = fin.keep_clear(position)
	if state not in ["sweep_wind", "sweep", "sweep_end", "stunned", "jib_stuck"]:
		var aim := lock if (state == "slam" and st_t < 0.4) or F1043.falling(state) else hero_flat
		var want_turn := atan2(aim.x - position.x, aim.z - position.z)
		turn_yaw += angle_difference(turn_yaw, want_turn) * (1.0 - exp(-F1043.steer(state, st_t, 3.5 if state == "slam" else 2.5) * speed * dt))
	# cab strike: Vesk grinds the track rail all the way up
	if phase == 2 and not rail.locked and player.get("riding") and player.get("rail") == rail:
		if float(player.get("rail_off")) >= float(rail.length) - 0.9: _cab_strike()
	if state == "idle" and st_t <= 0.0: _pick_attack(speed, angry)
	match state:
		"slam":
			B198.slam_tick(self, st_t, dt)
			if st_t > 0.4:
				lock = hero_flat
				var off := lock - Vector3(position.x, 0, position.z)
				var l := off.length()
				var min_r := 0.8 + BOOM * cos(1.1)
				if l < min_r: lock = Vector3(position.x, 0, position.z) + (off / l if l > 0.01 else Vector3(sin(turn_yaw), 0, cos(turn_yaw))) * min_r
				lock = F1043.ring(lock, position)      # f1043: the ring lies where the magnet can land
			var reach := clampf(Vector2(lock.x - position.x, lock.z - position.z).length(), 4.0, 10.5)
			pitch += (minf(1.1, acos(clampf((reach - 0.8) / BOOM, -1, 1))) - pitch) * (1.0 - exp(-F1043.steer(state, st_t, 6.0) * dt))
			warn.global_position = Vector3(lock.x, position.y + 0.05, lock.z)
			warn_mat.albedo_color.a = (0.5 + preload("res://scripts/level/a11y495/a11y495.gd").wave(t, 20.0) * 0.2) if st_t > 0.4 else 0.95
			for c in crates: c.charge = 1.0 if _in_pull(c, lock) else 0.0
			if st_t <= 0.0: state = "drop"; st_t = 0.18
		"spray":
			st_t = B198.spray_tick(self, st_t, dt)
			pitch += (0.9 - pitch) * (1.0 - exp(-3.0 * dt))
			Game.glow(cab_glow, 0.5 + clampf(1.0 - st_t / 0.8, 0, 1) * 10.0 * (0.7 + 0.3 * preload("res://scripts/level/a11y495/a11y495.gd").wave(t, 40.0)))
			var from := center() + Vector3(sin(turn_yaw) * 1.4, -0.1, cos(turn_yaw) * 1.4)
			# tell: an aim line for every rivet; they freeze (and brighten) for the last beat, so a sidestep works
			if st_t > 0.28 or no_feel: fan_aim = hero + Vector3(0, 0.9, 0)
			if not no_feel and st_t < 0.6 and st_t > 0.0: _fan_tell(from, clampf(1.0 - st_t / 0.6, 0, 1), st_t <= 0.28)
			if st_t <= 0.0:
				for tgt in _fan_targets(from, fan_aim): combat.enemy_shot(from, tgt)
				_fan_hide()
				sprays -= 1; st_t = 0.55; Snd.at("crane_spray", from, 2)
				FX.sparks(from, Color(1, 0.6, 0.3), 12, 5.0)
				Game.glow_to(cab_glow, 0.5)
				if sprays <= 0: state = "idle"; st_t = spec.idle_gap * randf_range(1.4, 2.0) / speed
		"crew":
			if phase == 1: pitch += (0.5 - pitch) * (1.0 - exp(-3.0 * dt))
			if st_t <= 0.0:
				for i in (spec.crew_n[1] if angry else spec.crew_n[0]):
					var a := randf() * TAU
					var r := randf_range(4, 7)
					var x := clampf(hero.x + sin(a) * r, area.position.x + 1.5, area.end.x - 1.5)
					var z := clampf(hero.z + cos(a) * r, area.position.y + 1.5, area.end.y - 1.5)
					if spawn_roller.is_valid(): spawn_roller.call(Vector3(x, position.y, z))
				Snd.at("crane_warn", center(), -2, 0.15)
				state = "idle"; st_t = spec.idle_gap * 1.2 / speed
		"sweep_wind":
			jib_h += (JIB_DOWN - jib_h) * (1.0 - exp(-6.0 * dt))
			turn_yaw -= sweep_dir * 0.45 * dt     # pull back before swinging
			if randf() < 0.4: FX.sparks(magnet.global_position, Color(1, 0.7, 0.3), 3, 3.0)
			if st_t <= 0.0: state = "sweep"; spin_v = 0.0; swept = 0.0; Snd.at("crane_move", position, 4, 0.0)
		"sweep":
			jib_h = JIB_DOWN
			var top: float = spec.teach_spin if sweep_teach else (spec.sweep_spin if not angry else spec.sweep_spin_angry)
			spin_v = minf(spin_v + 5.0 * dt, top)
			if sweep_teach: _call_jump()
			var prev := turn_yaw
			turn_yaw += sweep_dir * spin_v * dt
			swept += spin_v * dt
			_sweep_hit(prev, turn_yaw)
			_sweep_crates(prev, turn_yaw)
			if randf() < 0.8: FX.sparks(magnet.global_position + Vector3(0, -0.2, 0), Color(1, 0.75, 0.35), 4, 4.0)
			if randf() < dt * 3.0: Snd.at("crane_move", magnet.global_position, -2, 0.15, 0.3)
			if swept >= sweep_goal: state = "sweep_end"; st_t = 0.9
		"sweep_end":
			spin_v = maxf(0.0, spin_v - 6.0 * dt)
			var prev := turn_yaw
			turn_yaw += sweep_dir * spin_v * dt
			_sweep_hit(prev, turn_yaw)
			if st_t < 0.5 and spec.grind_window <= 0.0: jib_h += (JIB_UP - jib_h) * (1.0 - exp(-4.0 * dt))
			if st_t <= 0.0: _after_sweep(speed)
		"jib_stuck": _jib_stuck(dt, speed)
		"quake_wind":
			# rears up on its tracks, shuddering, then crashes down
			var u := clampf(1.0 - st_t / 1.1, 0, 1)
			rotation.x = -0.16 * sin(minf(u, 0.85) / 0.85 * PI * 0.5) + sin(t * 40.0) * 0.008
			jib_h += (JIB_UP + 0.6 - jib_h) * (1.0 - exp(-4.0 * dt))
			if randf() < dt * 8.0: FX.puff(position + Vector3(randf_range(-2, 2), 0.2, randf_range(-2, 2)), Color(0.85, 0.75, 0.6))
			if st_t <= 0.0:
				rotation.x = 0.0
				FX.explosion(position + Vector3(0, 0.3, 0), 0.9); FX.shake(1.4); FX.stop(0.06)
				_quake_ring(); quake_next = B495.second_ring(self)
				state = "quake"; st_t = B495.quake_len(self)
		"quake":
			if st_t <= 0.0 and not B495.follow(self): state = "idle"; st_t = spec.idle_gap * randf_range(1.0, 1.4) / speed
		"stunned":
			if phase == 1: pitch += (0.25 - pitch) * (1.0 - exp(-4.0 * dt))
			jib_h += (0.45 - jib_h) * (1.0 - exp(-8.0 * dt))
			if randf() < dt * 10.0: FX.sparks(center() + Vector3(randf_range(-1, 1), randf_range(-0.5, 1), randf_range(-1, 1)), Color(1, 0.8, 0.4), 8, 5.0)
			if randf() < dt * 6.0: FX.smoke_trail(center() + Vector3(0, 1.2, 0), 1.5)
			if stun_t <= 0.0: state = "idle"; st_t = 0.6; stun_immune = Finale.STUN_IMMUNE; Snd.at("crane_warn", center(), 0, 0.0)
		"shutter":
			if st_t <= 0.0: state = "idle"; st_t = 0.5
		"overtime": pol.step_overtime(dt)
		"deck": pol.step_deck(dt)
		"idle":
			if phase == 1: pitch += (0.55 - pitch) * (1.0 - exp(-2.0 * dt))
			else: jib_h += (JIB_UP - jib_h) * (1.0 - exp(-3.0 * dt))
			# phase 1: restock the crates the magnet drags around
			restock_cd -= dt
			if phase == 1 and restock_cd <= 0.0 and crates.size() < 3 and area.size.x > 0.0:
				restock_cd = 9.0
				for i in 2:
					var c := area.get_center() + Vector2(randf_range(-12, 12), randf_range(-9, 9))
					var p := Vector3(c.x, 0, c.y)
					if p.distance_to(hero_flat) > 3.5 and p.distance_to(Vector3(position.x, 0, position.z)) > 4.0: _add_crate(p, true)
	# the slam lands
	if state == "drop" or state == "hold": _magnet_slam(dt, hero, speed)

func _pick_attack(speed: float, angry: bool) -> void:
	var opts: Array
	if phase == 1:
		opts = ["slam", "slam", "spray"]
		if hp < BOSS_HP * spec.crew_at and _bots_in_arena() < 3: opts.append("crew")
	else:
		opts = ["sweep", "sweep", "spray"]
		if _bots_in_arena() < 3: opts.append("crew")
		if not no_feel: B495.options(self, opts, angry)   # boss495
		if angry and not no_feel: opts.append("quake"); opts.append("quake")
		if angry and pol and pol.can_deck() and spec.live_deck: opts.erase("quake"); opts.append("deck"); opts.append("deck")
		if fin and fin.can_shutter(): opts.append("shutter")
		if fin and fin.shut_t > 0.0: opts.erase("spray")     # the rivet port is behind the plate
	var nxt: String = opts.pick_random()
	if nxt == last_attack and randf() < 0.7:
		var others := opts.filter(func(o): return o != nxt)
		if not others.is_empty(): nxt = others.pick_random()
	nxt = B495.pick(self, nxt, opts, angry)   # boss495
	if phase == 2 and sweeps_done == 0 and spec.teach_sweeps > 0: nxt = "sweep"     # boss33: phase 2 opens on its new move
	if force_next == "shutter" and not (fin and fin.can_shutter()): nxt = "sweep" if phase == 2 else nxt
	elif force_next == "deck" and not (pol and pol.can_deck()): pass     # (no Live Deck before Overtime)
	elif force_next != "" and not (force_next in ["sweep", "quake", "shutter"] and phase == 1) and not (force_next == "slam" and phase == 2): nxt = force_next
	last_attack = nxt; state = nxt
	match nxt:
		"slam":
			st_t = spec.slam_tell / speed; warn.visible = true; Snd.at("crane_warn", position, 0, 0.0); B495.slam_start(self)
			if not said_slam: said_slam = true; Game.say("boss_slam")
		"spray": st_t = 0.8; sprays = 2 if (phase == 2 or angry) else 1
		"crew": st_t = 1.2
		"shutter": st_t = 0.7; fin.shutter_down()
		"deck": pol.start_deck()
		"quake":
			state = "quake_wind"; st_t = 1.1
			Game.combat_event.emit("boss_quake", position)
			FX.warn_ring(Vector3(position.x, position.y, position.z), 4.0, 1.1, Color(1, 0.45, 0.15))
			Snd.at("crane_warn", center(), 3, 0.0)
			Snd.at("enemy_windup_slam" if Snd.has_sound("enemy_windup_slam") else "chars_crane_roar", center(), 0, 0.05)
		"sweep":
			state = "sweep_wind"; st_t = 1.4; sweep_hit_done = false
			sweep_dir = 1.0 if randf() < 0.5 else -1.0
			sweep_goal = TAU * (spec.sweep_laps_angry if angry else spec.sweep_laps)
			# boss33 sweep teach: the first sweeps after the rip are one slow lap with a longer wind-up, and call the jump
			sweep_teach = sweeps_done < spec.teach_sweeps and not angry; jump_called = false
			sweeps_done += 1
			if sweep_teach: st_t = 1.9; sweep_goal = TAU
			FX.warn_ring(Vector3(position.x, position.y, position.z), JIB_Z + BOOM + 1.2, 1.4, Color(1, 0.25, 0.12))
			Snd.at("crane_warn", center(), 3, 0.0)

func _in_pull(c: Node3D, at: Vector3) -> bool:
	return Vector2(c.global_position.x - at.x, c.global_position.z - at.z).length() < PULL_R

## The magnet drops, lands, holds, and lifts again. On landing it drags the crates in.
func _magnet_slam(dt: float, hero: Vector3, speed: float) -> void:
	if state == "drop":
		if mag.y <= position.y + 0.35:
			var hp_ := Vector3(mag.x, position.y, mag.z)
			FX.explosion(hp_ + Vector3(0, 0.3, 0), 1.2); FX.ring(hp_ + Vector3(0, 0.06, 0), Color(1, 0.3, 0.2), 1.3); FX.shake(1.3); Snd.at("crane_slam", hp_, 4)
			if Vector2(hero.x - hp_.x, hero.z - hp_.z).length() < 2.2 and hero.y < position.y + 1.4: combat.hurt_player(2, hp_)
			state = "hold"; st_t = B495.hold_time(self, (1.35 if fin and fin.proxy else 1.0) / speed); warn.visible = false
			_pull_crates(hp_)
	elif state == "hold":
		if st_t <= 0.0 and not B495.again(self):   # boss495: the second drop of a pair
			state = "idle"; st_t = spec.idle_gap * randf_range(1.3, 1.9) / speed
			for c in crates: c.charge = 0.0

## Drag every crate in reach toward the magnet: they stop in a ring around it.
func _pull_crates(at: Vector3) -> void:
	var any := false
	for c in crates:
		c.charge = 0.6
		if not _in_pull(c, at): continue
		var d: Vector3 = c.global_position - at; d.y = 0
		var stop := at + (d.normalized() if d.length() > 0.1 else Vector3.FORWARD) * 2.1
		c.pull(stop); any = true
	# other systems' crates (group "crate") get dragged too, without the knockdown
	for c in get_tree().get_nodes_in_group("crate"):
		if c.is_in_group("magnet_crate") or not (c is Node3D) or c.get("dead"): continue
		if BOLTED and c is Finale.Piece: continue     # post1102: the yard magnets' 8 m posts are bolted down (they slid up to 16 m across the yard)
		var d: Vector3 = (c as Node3D).global_position - at; d.y = 0
		if d.length() > PULL_R or d.length() < 2.2: continue
		var tw := (c as Node3D).create_tween()
		tw.tween_property(c, "global_position", (c as Node3D).global_position - d.normalized() * (d.length() - 2.1), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		any = true
	if any: Snd.at("hook_latch", at, 2, 0.1)

## Crates in the jib's path get smashed (sprockets fly).
func _sweep_crates(a0: float, a1: float) -> void:
	for c in crates:
		var d := Vector2(c.global_position.x - position.x, c.global_position.z - position.z)
		var r := d.length()
		if r < 2.0 or r > JIB_Z + BOOM + 1.3: continue
		var ap := atan2(d.x, d.y)
		var da0 := angle_difference(a0, ap)
		var da1 := angle_difference(a1, ap)
		if (signf(da0) != signf(da1) and absf(da0) < 1.5) or absf(da1) * r < 0.9: c.smash()

## The jib swept from angle a0 to a1 this frame: hit Vesk if he's in its path and not above it.
func _sweep_hit(a0: float, a1: float) -> void:
	var p := player.global_position
	var d := Vector2(p.x - position.x, p.z - position.z)
	var r := d.length()
	if r < 2.0 or r > JIB_Z + BOOM + 1.3: return
	if p.y - position.y > SWEEP_HIT_Y or combat.invuln > 0.0: return
	if sweep_hit_done and not no_sweep_grace: return
	var ap := atan2(d.x, d.y)
	var da0 := angle_difference(a0, ap)
	var da1 := angle_difference(a1, ap)
	var crossed := signf(da0) != signf(da1) and absf(da0) < 1.5
	if crossed or absf(da1) * r < 0.55:
		combat.hurt_player(2, position)
		sweep_hit_done = true
		var out := Vector3(d.x, 0, d.y).normalized()
		var tang := Vector3(cos(a1), 0, -sin(a1)) * sweep_dir
		player.velocity += K318.push(player, out * 5.0 + tang * 6.0 + Vector3(0, 7.0, 0), "sweep")
		FX.sparks(p + Vector3(0, 0.9, 0), Color(1, 0.8, 0.5), 16, 7.0); FX.shake(1.0)
		Snd.at("melee_hit", p, 2)

## boss33 sweep teach: on a teaching lap, call the jump just before the jib reaches Vesk (he is in its reach and
## on the ground). Once per sweep.
func _call_jump() -> void:
	if jump_called or combat == null: return
	var p := player.global_position
	var d := Vector2(p.x - position.x, p.z - position.z)
	var r := d.length()
	if r < 2.0 or r > JIB_Z + BOOM + 1.3 or p.y - position.y > SWEEP_HIT_Y: return
	var gap := angle_difference(turn_yaw, atan2(d.x, d.y)) * sweep_dir
	if gap < 0.0: gap += TAU
	if gap / maxf(spin_v, 1.2) > 0.75: return
	jump_called = true
	P39.callout(combat, p + Vector3(0, 2.3, 0), "JUMP!", Color(1, 0.85, 0.3), 56)   # ux39: big HUD words on phones
	if Engine.has_meta("et_log"): print("[boss] jump called (sweep %d)" % sweeps_done)
	if not A35.jump_cue(): Snd.at("crane_warn", p, -6, 0.1, 0.0)     # audio35: a rising slide-whistle cue

## boss33 grind window: after a sweep in phase 2 the jib jams into the deck for spec.grind_window seconds. The crane
## strains and doesn't attack, the track rail unlocks (if it was cooling down) and pulses gold, and its foot pulses
## a gold ring: the plan's "double jump the jib, then grind the rail up to the cab" as one readable beat. A ride
## that has started holds the window open until it ends (in the cab, or off the rail).
func _after_sweep(speed: float) -> void:
	if spec.grind_window <= 0.0 or phase != 2 or hp <= 0.0:
		state = "idle"; st_t = spec.idle_gap * randf_range(1.3, 1.8) / speed
		return
	state = "jib_stuck"; st_t = spec.grind_window; stuck_n += 1
	if rail.locked: _rail_lock(false); rail_cd = 0.0; Snd.at("rail_unlock", position, -2)
	var mp := Vector3(magnet.global_position.x, position.y + 0.2, magnet.global_position.z)
	FX.explosion(mp, 0.7); FX.ring(mp, Color(1, 0.7, 0.3), 1.2); FX.shake(0.8)
	Snd.at("crane_slam", mp, 2, 0.1)
	A35.jib_jam(mp)     # audio35: the jib crunching into the deck, then the crane straining against it
	if strain_snd == null or not is_instance_valid(strain_snd): strain_snd = A35.strain(self)
	pulse_n = 0
	if combat:
		P39.callout(combat, center() + Vector3(0, 2.4, 0), "JIB STUCK!", Color(1, 0.8, 0.35), 46)
		if stuck_n <= 2:
			P39.callout(combat, _rail_foot() + Vector3(0, 1.8, 0), "GRIND!", Color(1, 0.75, 0.25), 50)
			A35.grind_cue()
	beacon_t = 0.0
	if Engine.has_meta("et_log"): print("[boss] jib stuck (grind window %d)" % stuck_n)

var beacon_t := 0.0
var stuck_glow := false

func _rail_foot() -> Vector3:
	return rail_path.to_global((rail.curve as Curve3D).get_point_position(0))

func _jib_stuck(dt: float, speed: float) -> void:
	jib_h += (0.5 - jib_h) * (1.0 - exp(-12.0 * dt))
	turn_yaw += sin(t * 31.0) * 0.004                       # straining against it
	if randf() < dt * 8.0: FX.sparks(magnet.global_position, Color(1, 0.75, 0.35), 4, 3.5)
	if not rail.locked:
		rail_glow.emission = Color(1.0, 0.78, 0.25); stuck_glow = true
		# (reduced flashing: a slow, gentle swell of the gold instead of the fast pulse)
		if Game.calm(): Game.glow(rail_glow, 5.0 + 1.0 * sin(t * 3.0))
		else: rail_glow.emission_energy_multiplier = 8.0 + 5.0 * sin(t * 9.0)
		beacon_t -= dt
		if beacon_t <= 0.0:
			beacon_t = 0.6
			FX.ring(_rail_foot() + Vector3(0, 0.08, 0), Color(1, 0.75, 0.25), 0.8)
			pulse_n += 1
			if pulse_n % 2 == 1: A35.rail_pulse(_rail_foot() + Vector3(0, 0.5, 0))     # audio35: every other ring
	if player.get("riding") and player.get("rail") == rail: st_t = maxf(st_t, 0.25)
	if st_t <= 0.0:
		_stuck_end()
		state = "idle"; st_t = spec.idle_gap * 0.9 / speed
		Snd.at("crane_move", position, 2, 0.1)

## audio35: the strain loop fades out quickly as the jib comes free (or the window is cut short)
func _strain_off() -> void:
	var s := strain_snd; strain_snd = null
	if not is_instance_valid(s): return
	var tw := s.create_tween(); tw.tween_property(s, "volume_db", -40.0, 0.25); tw.tween_callback(s.queue_free)

func _stuck_end() -> void:
	if stuck_glow: stuck_glow = false; _rail_lock(rail.locked)     # (back to its plain glow)

func _cab_strike() -> void:
	if fin: fin.cab_struck()
	_hurt(spec.cab_strike)
	if combat: combat.damage_number(center() + Vector3(0, 1.2, 0), spec.cab_strike, hp <= 0.0)
	FX.explosion(center() + Vector3(0, 1.0, 0), 1.3, flash_mats.slice(0, 1)); FX.stop(0.12); FX.shake(1.6)
	Snd.at("explode_big", center(), 2, 0.05); Snd.at("melee_hit", center(), 4)
	# bounce Vesk off the cab and lock the rail for a while
	player.riding = false; player.rail_cool = 0.8
	var out := player.global_position - position; out.y = 0
	out = out.normalized() if out.length() > 0.1 else Vector3(sin(yaw), 0, cos(yaw))
	player.velocity = K318.push(player, out * 7.0 + Vector3(0, 11.0, 0), "cab")
	player.jumps = 1
	_rail_lock(true); rail_cd = 8.0
	if hp > 0.0:
		state = "stunned"; stun_t = spec.cab_stun; warn.visible = false; _stuck_end()
		Snd.at("crane_slam", position, 0); Snd.at("crane_stun", position, 2)

# ---------- phase change ----------
func _start_rip() -> void:
	pending_rip = false
	state = "rip"; st_t = 4.0; rip_stage = 0; rip_from = position
	warn.visible = false
	for c in crates: c.charge = 0.0
	half.emit()
	Snd.at("crane_warn", center(), 4, 0.0)
	eye_mat.emission = Color(1, 0.4, 0.08)
	_fan_hide()
	if pol: pol.on_rip()
	if not no_feel:
		# the turning point lands as a beat: a slow-motion roar, the turret reels
		FX.slow(0.35, 0.7); FX.shake(1.2)
		Snd.at("chars_crane_roar", center(), 4, 0.0)
		rock_v += Vector2(-3.0, randf_range(-1.5, 1.5))

func _rip(dt: float, to_hero: Vector3) -> void:
	var k := 4.0 - st_t   # time since the rip started
	var c := area.get_center() if area.size.x > 0 else Vector2(position.x, position.z)
	if k < 1.3:
		# drive to the middle, shaking
		var u := clampf(k / 1.2, 0, 1)
		position = Vector3(lerpf(rip_from.x, c.x, u * u * (3 - 2 * u)), position.y, lerpf(rip_from.z, c.y, u * u * (3 - 2 * u)))
		rotation.z = sin(t * 35.0) * 0.02
		pitch += (1.0 - pitch) * (1.0 - exp(-3.0 * dt))
		turn_yaw += angle_difference(turn_yaw, atan2(to_hero.x, to_hero.z)) * (1.0 - exp(-3.0 * dt))
		if randf() < dt * 12.0: FX.sparks(stub.global_position, Color(1, 0.7, 0.3), 6, 4.0)
		if randf() < dt * 3.0: Snd.at("crane_move", position, -2, 0.1, 0.2)
	elif rip_stage == 0:
		rip_stage = 1
		FX.explosion(stub.global_position, 1.2); FX.shake(1.4); FX.stop(0.08)
		Snd.at("crane_rip", stub.global_position, 4); Snd.at("explode_small", stub.global_position, 2)
	elif k < 2.3:
		# the jib tears free, flips up, then swings down into the cab's grip
		var u := clampf((k - 1.3) / 1.0, 0, 1)
		pitch = lerpf(1.0, 1.5, sin(u * PI)) if u < 0.5 else lerpf(1.5, 0.0, (u - 0.5) * 2.0)
		boom.position = Vector3(0, 2.5, 0.8).lerp(Vector3(0, JIB_UP - 1.6, JIB_Z), u)
		boom.scale = Vector3(1, lerpf(1.0, 1.6, u), 1)
		rotation.z = sin(t * 35.0) * 0.015
	elif rip_stage == 1:
		rip_stage = 2; pitch = 0.0; rotation.z = 0.0
		boom.position = Vector3(0, JIB_UP - 1.6, JIB_Z); boom.scale = Vector3(1, 1.6, 1)
		jib_h = JIB_UP
		for o in outriggers: o.visible = true; o.position.y = 1.2
		Snd.at("crane_move", position, 2)
	elif k < 2.8:
		for o in outriggers: o.position.y = maxf(0.0, o.position.y - dt * 6.0)
	elif rip_stage == 2:
		rip_stage = 3
		for o in outriggers:
			o.position.y = 0.0
			FX.puff(o.global_position + Vector3(0, 0.2, 0)); FX.ring(o.global_position + Vector3(0, 0.05, 0), Color(1, 0.7, 0.4), 0.5)
		FX.shake(1.2); Snd.at("crane_slam", position, 4)
		phase = 2
		if not no_feel:
			# the outriggers hit like a shockwave: Vesk and any bots are shoved back, alarms come on
			FX.ring(position + Vector3(0, 0.1, 0), Color(1, 0.55, 0.25), 2.6)
			var d := player.global_position - position; d.y = 0
			if d.length() < 9.0 and d.length() > 0.1:
				player.velocity += K318.push(player, d.normalized() * minf(6.0, (9.0 - d.length()) * 0.9) + Vector3(0, 3.5, 0), "shock")
			for b in get_tree().get_nodes_in_group("bots"):
				if b.dead or not b.has_method("knock"): continue
				var bd: Vector3 = (b as Node3D).global_position - position; bd.y = 0
				if bd.length() < 10.0 and bd.length() > 0.1: b.knock(bd.normalized() * 3.0)
			_alarm_on()
			Snd.at("zone_alarm", position, -2, 0.0)
		Game.combat_event.emit("boss_phase2", position)
		if pol: pol.on_phase2()
		if not no_repair: _toss_repair()
		if fin: fin.phase2()
		rail_path.visible = true; _rail_lock(false); _rail_on(true); rail_cd = 0.0
		Snd.at("rail_unlock", position, 2)
		if Game.hud and Game.hud.has_method("show_banner"):
			if spec.teach_sweeps > 0:     # (boss33: in the order it happens: the sweep comes first now)
				Game.hud.show_banner("JUMP THE JIB", "Double jump the sweep, then grind the track rail up to the cab!", Color(1, 0.75, 0.3))
			else: Game.hud.show_banner("GRIND THE TRACK RAIL", "Ride it up and ram the cab. Double jump the jib!", Color(1, 0.75, 0.3))
	if st_t <= 0.0:
		state = "idle"; st_t = 1.0
		last_attack = "spray"   # open phase 2 with a sweep more often than not

## Breather: the tool locker on the torn jib bursts and lobs repair cells out to land round Vesk
## (a couple of metres from him, on the crane's side), where they home in on him as pickups do.
func _toss_repair() -> void:
	if combat == null or not combat.has_method("drop_cell") or player == null: return
	var n: int = REPAIR_CELLS[clampi(Game.difficulty, 0, REPAIR_CELLS.size() - 1)]
	var from := stub.global_position if stub else center()
	var hero := player.global_position
	var to := hero - from; to.y = 0
	var base := atan2(-to.x, -to.z) if to.length() > 0.5 else randf() * TAU     # Vesk's side facing the crane
	FX.sparks(from, Color(0.4, 1.0, 0.6), 14, 5.0)
	Snd.at("cell_pickup", from, 0, 0.1, 0.0)
	for i in n:
		# a little fan on the crane's side of him, inside the pickup pull (3.5 m) so they come to him
		var a := base + (float(i) - (n - 1) * 0.5) * 0.9 + randf_range(-0.15, 0.15)
		var land := hero + Vector3(sin(a), 0, cos(a)) * randf_range(1.6, 2.4)
		if area.size.x > 0:
			land.x = clampf(land.x, area.position.x + 1.5, area.end.x - 1.5)
			land.z = clampf(land.z, area.position.y + 1.5, area.end.y - 1.5)
		combat.drop_cell(from)
		var p: Dictionary = combat.pickups[combat.pickups.size() - 1]
		var tt := 0.9 + i * 0.12                       # flight time (pickups fall at 20 m/s2)
		var d := land - from
		p.vel = Vector3(d.x / tt, (d.y + 0.5 * 20.0 * tt * tt) / tt, d.z / tt)
		p.pull = tt + 0.1                              # it lands before it homes in on Vesk
	if Engine.has_meta("et_log"): print("[boss] repair cells tossed: %d" % n)

# ---------- death ----------
func _start_dying() -> void:
	state = "dying"; st_t = 3.4; warn.visible = false
	_fan_hide(); _clear_quakes(); rotation.x = 0.0
	if not no_feel:
		FX.slow(0.3, 0.9)     # the finishing blow lands in slow motion
		rock_v += Vector2(-4.0, randf_range(-2.0, 2.0)); hiccup_t = 0.5
	_rail_on(false); rail_path.visible = false
	for c in crates: c.charge = 0.0
	Snd.at("crane_warn", center(), 4, 0.0); Snd.at("boss_defeat", center(), 6, 0.0)
	FX.stop(0.15); FX.shake(1.5)
	Game.boss_health.emit(NAME, 0.0)
	if pol: pol.on_dying()

## Returns true once the crane is gone.
func _dying(dt: float) -> bool:
	if randf() < dt * 14.0: FX.explosion(center() + Vector3(randf_range(-1.8, 1.8), randf_range(-1.5, 1.5), randf_range(-1.8, 1.8)), randf_range(0.4, 0.8))
	if randf() < dt * 10.0: FX.smoke_trail(position + Vector3(randf_range(-2, 2), 2.5, randf_range(-2, 2)), 2.0)
	if randf() < dt * 4.0: Snd.at("explode_small", center(), 0, 0.2, 0.1)
	var k := 3.4 - st_t
	if not no_feel:
		# death throes: it hiccups, bucking on its tracks with a pop of fire and a puff of bolts
		hiccup_t -= dt
		if hiccup_t <= 0.0 and st_t > 0.5:
			hiccup_t = randf_range(0.45, 0.7)
			rock_v += Vector2(randf_range(-3.0, -1.5), randf_range(-2.5, 2.5))
			FX.explosion(center() + Vector3(randf_range(-1, 1), 0.8, randf_range(-1, 1)), 0.6)
			ScrapBurst.burst(get_parent(), center() + Vector3(0, 0.8, 0), 1.0, G931.paint(self, skin_mats), 4)
			Snd.at("chars_crane_hurt", center(), -2, 0.15, 0.3); Snd.at("boss_hiccup", center(), 0, 0.12, 0.2)
	rotation.z = sin(t * 30.0) * 0.03 + (0.0 if k < 2.2 else (k - 2.2) * 0.22)
	turn_yaw += dt * (0.5 + k * 0.8)
	if phase == 1: pitch = maxf(-0.25, pitch - dt * 0.5)
	else: jib_h = maxf(0.4, jib_h - dt * 2.0)
	var D407 := preload("res://scripts/level/death407/death407.gd")     # death407: the eye sputters out instead of staying lit more and more
	Game.glow(eye_mat, D407.crane_eye(k, t) if D407.ON else (8.0 if sin(t * 22.0) > 0.3 - k * 0.3 else 0.0))
	G931.lean(self)
	_pose(dt, player.global_position)
	G931.hold_jib(self)
	if st_t <= 0.0:
		var at := center()
		FX.death_burst(at, 2.6, flash_mats.slice(0, 2), Color(1, 0.75, 0.3)); FX.explosion(position + Vector3(0, 1, 0), 2.0)
		FX.shake(2.2); Snd.at("explode_big", at, 6, 0.0)
		var rest: Array[Callable] = [func() -> void: dead_at.emit(at),      # o1070: what follows, one a frame
			func() -> void: preload("res://scripts/systems/fx59.gd").big_moment(at - Vector3(0, 0.5, 0), 2.5, true)]   # fx59: the extra-big moment
		var thrown: Array = []
		if not no_feel:
			# the cab blows off the turret and the magnet drops, tumbling with the scrap
			for n in [cab_model, mag_model]: if n and is_instance_valid(n): thrown.append(n)
			if cab_model: cab_model.set_meta(&"g931", true)
			cab_model = null; mag_model = null
			FX.ring(position + Vector3(0, 0.1, 0), Color(1, 0.8, 0.4), 3.0)
			FX.slow(0.4, 0.5)
		var scrap := ScrapBurst.burst(get_parent(), at, 2.4, G931.paint(self, skin_mats), 26, thrown)
		if not no_feel: G931.wreck(self, scrap)
		rest.append_array(O1070.crates(crates))
		crates.clear()
		rotation.z = 0.0
		if pol: pol.on_dead()
		_hide(); O1070.one_a_frame(self, rest)
		return true
	return false

# ---------- pose: turret, jib, magnet, cable ----------
func _pose(dt: float, _hero: Vector3) -> void:
	rotation.y = yaw
	turn.rotation.y = turn_yaw - yaw
	if phase == 1 or state == "rip":
		boom.rotation.x = -pitch
	else:
		boom.rotation.x = 0.0
		boom.position.y = jib_h - 1.6
	var tip_w := tip.global_position
	var mag_y: float
	if phase == 1 and state != "rip":
		if state == "drop":
			mag_y = maxf(position.y + 0.3, mag.y - dt * 60.0)
		elif state == "hold":
			mag_y = position.y + 0.3
		else:
			mag_y = mag.y + (minf(tip_w.y - 1.5, position.y + 6.0) - mag.y) * (1.0 - exp(-3.0 * dt))
		mag = Vector3(tip_w.x, mag_y, tip_w.z)
	else:
		# hanging off the jib tip, dragging along the ground when the jib is low
		mag_y = maxf(position.y + 0.3, tip_w.y - 1.4)
		mag = Vector3(tip_w.x, mag.y + (mag_y - mag.y) * (1.0 - exp(-10.0 * dt)), tip_w.z)
	magnet.global_position = mag
	magnet.rotation.y = turn_yaw
	Game.glow(mag_mat, 8.0 if (state in ["slam", "drop", "sweep_wind", "sweep"]) else 3.0)
	var top := tip_w
	var bot := mag + Vector3(0, 1.5 if mag_model else 0.6, 0)
	cable.global_position = (top + bot) * 0.5
	cable.scale = Vector3(1, maxf(0.05, top.distance_to(bot)), 1)
	if state != "dying":
		var hot := phase == 2
		var A495 := preload("res://scripts/level/a11y495/a11y495.gd")   # a11y495: reduced flashing pulses the visor slowly
		var ev := (10.0 if hot else 6.0) + A495.wave(t, 14.0 if hot else 5.0) * 3.0
		if stun_t > 0.0: ev = 2.0 if A495.wave(t, 18.0) > 0.0 else 0.0
		Game.glow(eye_mat, ev)
	if phase == 2 and state != "dying" and randf() < dt * 4.0: FX.smoke_trail(stub.global_position + Vector3(0, 0.3, 0), 1.0)
	if intro_warn and not is_instance_valid(intro_warn): intro_warn = null
