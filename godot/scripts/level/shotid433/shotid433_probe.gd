extends Node
## shotid433 probe (`--shotid433-probe=<tsv>`, with `--no-title --no-cutscenes --liberate=all --no-bots --at=pz_busker`,
## engine `--fixed-fps 60` before `--`): for every level 1 weapon state a player can have (each gun at V1 / V3 / V5,
## and each upgrade path fully bought at V5, plus the Vent Lance), holds fire at the nearest wall for a few seconds, then
## swaps between every pair of guns and fires at once. Logs everything a shot makes:
##   NODE   every node added while a gun is firing, with its colour (meshes: emission / albedo, particles, lights,
##          decals) and who made it (script:function from the call stack): flash pieces, bolts, trails, sparks, impacts
##   FLASH  the pooled muzzle flash (core material + flash light colour) each time it is shown
##   SND    every sound started, with how many of the same sound are playing at that moment (tail pile-up)
##   SHOT   each shot (weapon, state, combat.fired count) and the gap between the drawn muzzle and the bolt's start
##   SWAP   the first shot after a swap: frames from the equip to the first flash / fire sound, and anything of the old
##          gun still made after the swap (its sound tails, rack timers, flash colour)
## Summarise with tools/shotid433_sum.py. Quits at the end.

static var I: Node = null
static var LOG := false
var f: FileAccess
var state := ""
var t := 0.0
var started := false
var home := Vector3.ZERO
var face := 0.0
var steps: Array = []
var si := -1
var st := 0.0
var swap_from := ""
var swap_to := ""
var swap_t := -1.0
var _flash_seen := 0
var _fired_seen := 0
var _players: Array = []     # [AudioStreamPlayer*, key]
var only := ""
var shots_dir := ""     # `--si433-shots=<dir>` (xvfb): one still per fire state, the frame after a shot 1.2 s in
var _shot_want := false
var _shot_done := -1

const HOLD := 3.0
const REST := 1.2

func _ready() -> void:
	I = self; LOG = true
	process_priority = -50
	var path := "user://shotid433.tsv"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shotid433-probe="): path = a.substr(18)
		elif a.begins_with("--si433-only="): only = a.substr(13)
		elif a.begins_with("--si433-shots="): shots_dir = a.substr(14)
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_line("t\tkind\tstate\ta\tb\tc\td\te\tf")
	get_tree().node_added.connect(_on_node)
	_go.call_deferred()

func _go() -> void:
	var gt := 0.0
	while gt < (8.0 if shots_dir != "" else 30.0):
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		gt += get_process_delta_time()
	var c = Game.combat
	for id in c.ORDER: Game.data.unlocked[id] = true
	c._load_weapons()
	home = Game.player.global_position
	if shots_dir == "": _find_wall()
	else: face = Game.cam.yaw   # stills: look the way the spot faces (down a lane, bolts and trails in view)
	_plan()
	started = true
	print("[shotid433] probe start at %s, %d steps" % [home, steps.size()])

## states: [name, weapon, level, mods, kind]
func _plan() -> void:
	var T = preload("res://scripts/systems/tuneup.gd")
	for id in Game.combat.ORDER:
		var tree: Dictionary = T.TREE[id]
		var list := [["%s v1" % id, id, 1, [], ""], ["%s v3" % id, id, 3, [], ""], ["%s v5" % id, id, 5, [], ""]]
		for pi in (tree.paths as Array).size():
			var p: Dictionary = tree.paths[pi]
			list.append(["%s v5 %s" % [id, str(p.name).to_lower().replace(" ", "_")], id, 5, [tree.root] + Array(p.ids), ""])
		if id == "arc_lancer":
			list.append(["arc_lancer v1 vent", id, 1, [], "vent"])
			list.append(["arc_lancer v5 vent", id, 5, [], "vent"])
		for s in list:
			if only == "" or (only.split(",") as Array).has(s[0]) or str(s[0]).begins_with(only): steps.append(["fire"] + s)
	if only == "" or (only.split(",") as Array).has("swap"):
		for a in Game.combat.ORDER:
			for b in Game.combat.ORDER:
				if a != b: steps.append(["swap", "%s>%s" % [a, b], a, b])

func _set_state(id: String, lv: int, mods: Array) -> void:
	var c = Game.combat
	c.wdata[id].xp = 0 if lv <= 1 else c.XP_STEPS[lv - 2]
	if not Game.data.has("mods"): Game.data["mods"] = {}
	var m: Dictionary = Game.data["mods"]
	m.clear()
	for k in mods: m[k] = true
	c.equip(id); c.heat = 0.0; c.overheated = false; c.cool = 0.0
	if c.uses_ammo(id): c.wdata[id].ammo = c.max_ammo(id)

func _physics_process(dt: float) -> void:
	if not started: return
	var c = Game.combat
	var pl = Game.player
	c.invuln = 99.0; c.hull = c.max_hull
	t += dt; st += dt
	pl.global_position = Vector3(home.x, pl.global_position.y, home.z); pl.velocity = Vector3(0, pl.velocity.y, 0)
	Game.cam.yaw = face; Game.cam.pitch = -0.08 if shots_dir == "" else 0.06
	_watch()
	if si < 0 or _step_done():
		Input.action_release("fire")
		si += 1; st = 0.0
		if si >= steps.size():
			f.flush(); print("[shotid433] probe done"); get_tree().quit(); return
		var s: Array = steps[si]
		state = s[1]
		if s[0] == "fire":
			_set_state(s[2], s[3], s[4])
		else:
			swap_from = s[2]; swap_to = s[3]; swap_t = -1.0
			_set_state(swap_from, 1, [])
		return
	var s2: Array = steps[si]
	if s2[0] == "fire":
		if st < 0.3 or st > 0.3 + HOLD + (4.6 if s2[5] == "vent" else 0.0): return
		var id: String = s2[2]
		if c.uses_ammo(id): c.wdata[id].ammo = c.max_ammo(id)
		if s2[5] == "vent":
			# build heat, then let go: one Vent Lance a cycle
			# (heat nets ~0.14 a second of fire; the vent needs 0.45 when fire is let go)
			if st - 0.3 < (4.2 if s2[3] < 5 else 7.0): Input.action_press("fire")   # (V5 heats slower)
			else: Input.action_release("fire")
		elif id == "arc_lancer":
			if c.overheated: Input.action_release("fire")
			else: Input.action_press("fire")
		elif id == "seeker_hive":
			# taps (a hold charges the lock volley)
			if fmod(st, 0.25) < 0.05: Input.action_press("fire")
			else: Input.action_release("fire")
		else:
			Input.action_press("fire")
	else:
		# swap: fire the old gun for 0.6 s, swap, fire the new one at once
		if st < 0.3: return
		if st < 0.9:
			if c.uses_ammo(swap_from): c.wdata[swap_from].ammo = c.max_ammo(swap_from)
			if swap_from == "seeker_hive":
				if fmod(st, 0.25) < 0.05: Input.action_press("fire")
				else: Input.action_release("fire")
			else: Input.action_press("fire")
			return
		if swap_t < 0.0:
			Input.action_release("fire")
			_set_state(swap_to, 1, [])
			swap_t = st
			_row("SWAP", ["equip", swap_from, swap_to, "", "", ""])
			state = "%s>%s after" % [swap_from, swap_to]
		if swap_to == "seeker_hive" and fmod(st - swap_t, 0.25) >= 0.05: Input.action_release("fire")
		else: Input.action_press("fire")

func _step_done() -> bool:
	var s: Array = steps[si]
	if s[0] == "fire": return st >= 0.3 + HOLD + REST + (4.6 if s[5] == "vent" else 0.0)
	return swap_t >= 0.0 and st - swap_t >= 1.2

## pooled flash shown / shots fired since last tick
func _watch() -> void:
	var c = Game.combat
	var feel = c.feel
	if feel and int(feel.flashes_shown) != _flash_seen:
		_flash_seen = int(feel.flashes_shown)
		var id: String = c.current
		var fl: Dictionary = feel.flashes.get(id, {})
		var core_c := _col_of(fl.core) if fl.has("core") else Color(0, 0, 0, 0)
		var lc: Color = feel.flash_light.light_color if feel.flash_light else Color(0, 0, 0, 0)
		var mz: Vector3 = Game.player._muzzle() if Game.player.has_method("_muzzle") else Vector3.ZERO
		var root: Node3D = fl.root if fl.has("root") else null
		_row("FLASH", [id, _hex(core_c), _hex(lc), "%.3f" % (root.global_position.distance_to(mz) if root else -1.0), _since_swap(), ""])
	var n := 0
	for k in c.fired: n += int(c.fired[k])
	if n != _fired_seen:
		_fired_seen = n
		_row("SHOT", [c.current, str(c.level(c.current)), _since_swap(), "", "", ""])

var _shot_flash := 0
func _process(_dt: float) -> void:
	# stills: the frame a flash is shown (flashes last ~55 ms, under one 15 fps frame), 1.5 s into a fire state
	if shots_dir == "" or not started or si < 0 or si >= steps.size() or _shot_done == si: return
	var feel = Game.combat.feel
	if feel == null: return
	var n := int(feel.flashes_shown)
	var fresh := n != _shot_flash
	_shot_flash = n
	if not fresh or steps[si][0] != "fire" or st < 1.5: return
	_shot_done = si
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(shots_dir)
	img.save_jpg("%s/%s.jpg" % [shots_dir, state.replace(" ", "_")], 0.9)

func _since_swap() -> String:
	return "%.3f" % (st - swap_t) if swap_t >= 0.0 else ""

func _on_node(n: Node) -> void:
	if not started or si < 0 or si >= steps.size(): return
	var col := _col_of(n)
	var cls := n.get_class()
	if col.a <= 0.0 and not (n is CPUParticles3D or n is GPUParticles3D or n is MeshInstance3D or n is Light3D or n is Decal): return
	var src := _src()
	if src.begins_with("shotid433"): return
	var p: Vector3 = (n as Node3D).global_position if n is Node3D and n.is_inside_tree() else Vector3.INF
	var d := p.distance_to(Game.player.global_position) if p != Vector3.INF else -1.0
	_row("NODE", [cls, _hex(col), src, "%.1f" % d, _since_swap(), Game.combat.current])

## FX hook: a pooled emitter reused (node_added doesn't see it)
static func emitted(p: Node, mat) -> void:
	if I == null or not I.started or I.si < 0: return
	var c := _mat_col(mat)
	I._row("NODE", ["CPUParticles3D", _hex(c), I._src(), "%.1f" % ((p as Node3D).global_position.distance_to(Game.player.global_position) if (p as Node3D).is_inside_tree() else -1.0), I._since_swap(), Game.combat.current])

## Snd hook: a sound started
static func heard(p: Node, key: String) -> void:
	if I == null: return
	I._heard(p, key)

func _heard(p: Node, key: String) -> void:
	if not started or si < 0: return
	var live: Array = []
	var same := 0
	for e in _players:
		var q = e[0]
		if is_instance_valid(q) and q.playing:
			live.append(e)
			if e[1] == key: same += 1
	_players = live
	_players.append([p, key])
	var len := 0.0
	if p.get("stream") and p.stream: len = p.stream.get_length()
	_row("SND", [key, str(same + 1), "%.2f" % len, _since_swap(), Game.combat.current, _src()])

func _row(kind: String, cols: Array) -> void:
	if f == null: return
	f.store_line("%.3f\t%s\t%s\t%s" % [t, kind, state, "\t".join(cols.map(func(x): return str(x)))])

func _src() -> String:
	var out: PackedStringArray = []
	for bt in Engine.capture_script_backtraces():
		for k in bt.get_frame_count():
			var fn := bt.get_frame_file(k).get_file().get_basename()
			if fn in ["shotid433_probe", "snd"]: continue
			out.append("%s:%s" % [fn, bt.get_frame_function(k)])
			if out.size() >= 2: break
		if out.size() >= 2: break
	return ">".join(out) if not out.is_empty() else "?"

static func _col_of(n) -> Color:
	if n == null: return Color(0, 0, 0, 0)
	if n is Light3D: return (n as Light3D).light_color
	if n is Decal: return (n as Decal).modulate
	if n is CPUParticles3D:
		var cp := n as CPUParticles3D
		if cp.color_ramp and cp.color_ramp.get_point_count() > 0: return cp.color_ramp.get_color(0) * cp.color
		var mc := _mat_col(cp.material_override)
		return mc if mc.a > 0.0 and cp.color == Color.WHITE else cp.color
	if n is GPUParticles3D:
		var pm = (n as GPUParticles3D).process_material
		if pm is ParticleProcessMaterial: return (pm as ParticleProcessMaterial).color
		return _mat_col((n as GPUParticles3D).material_override)
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var c := _mat_col(mi.material_override)
		if c.a <= 0.0 and mi.mesh and mi.mesh.get_surface_count() > 0: c = _mat_col(mi.get_active_material(0))
		return c
	if n is Sprite3D: return (n as Sprite3D).modulate
	return Color(0, 0, 0, 0)

static func _mat_col(m) -> Color:
	if m is StandardMaterial3D:
		var s := m as StandardMaterial3D
		if s.emission_enabled and s.emission.get_luminance() > 0.05: return s.emission * maxf(s.emission_energy_multiplier, 0.01)
		return s.albedo_color
	if m is ShaderMaterial:
		for k in ["color", "albedo", "tint", "col", "emission", "glow_color"]:
			var v = (m as ShaderMaterial).get_shader_parameter(k)
			if v is Color: return v
	return Color(0, 0, 0, 0)

static func _hex(c: Color) -> String:
	if c.a <= 0.0: return "-"
	var m := maxf(c.r, maxf(c.g, c.b))
	var k := 1.0 / m if m > 1.0 else 1.0
	return "%02x%02x%02x" % [int(clampf(c.r * k, 0, 1) * 255), int(clampf(c.g * k, 0, 1) * 255), int(clampf(c.b * k, 0, 1) * 255)]

## face the nearest wall 4-14 m away (impacts on a surface, not the sky)
func _find_wall() -> void:
	var pl = Game.player
	var space: PhysicsDirectSpaceState3D = (pl as Node3D).get_world_3d().direct_space_state
	var best := 99.0
	face = Game.cam.yaw
	for i in 36:
		var a := TAU * i / 36.0
		var d := Vector3(sin(a), 0, cos(a))
		var o: Vector3 = home + Vector3(0, 1.3, 0)
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 14.0, 1, [(pl as CollisionObject3D).get_rid()]))
		if h.is_empty() or absf((h.normal as Vector3).y) > 0.3: continue
		var dd := o.distance_to(h.position)
		if dd >= 4.0 and dd < best: best = dd; face = a
	print("[shotid433] wall at %.1f m, yaw %.2f" % [best, face])
