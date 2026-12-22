extends "res://scripts/level/fx495/fx495_bench.gd"
## fx496 surfaces bench (dev): fx495's small Forward+ set with a wall of six panels and a lawn, each hit through the real
## weapon_feel.impact() (its surface forced by name) or the wrench knock, stills like fx495_bench.gd. `--no-fx496` = before.
##   ... res://scripts/level/fx496/fx496_bench.tscn -- --fx495-out=/tmp/fx/on [--fx495-kinds=bolt,wrench,pellet] [--fx495-at=2,6,14,40]
## `--fx496-cost` (headless): 24 bolt hits, four to a surface, on and off in turn in the same run.
const X := preload("res://scripts/level/fx496/fx496.gd")
const H381 := preload("res://scripts/level/hitsurf381/hitsurf381.gd")
const I336 := preload("res://scripts/level/impactfx336/impactfx336.gd")
const NAMES := ["metal", "wood", "stone", "glass", "scrap", "foliage"]
var spots: Array = []      # [surface, spot, normal, body]
var feel: Node
class Arms extends Node3D:   # what weapon_feel asks of combat when a hit lands
	signal weapon_changed(id: String)
	const ORDER := ["arc_lancer"]
	var feel: Node; var fire_kick := 0.0
	var bolts: Array = []; var current := ""; var overheated := false; var heat := 0.0; var fire_held := 0.0; var sec_off := {arc_lancer = true}; var wheel_open := false
	const VENT_MIN := 1.0; const VENT_HOLD := 1.0
	func secondary_state() -> Dictionary: return {on = false, ready = false, count = 0}
	func weapon_color(_id: String) -> Color: return Color(0.6, 0.98, 1.0)

func _ready() -> void:
	super()
	var tex := {metal = "paint", wood = "wood", stone = "sandstone"}
	var cols := [Color(0.3, 0.42, 0.46), Color(0.45, 0.3, 0.18), Color(0.62, 0.56, 0.47), Color(0.25, 0.42, 0.5), Color(0.4, 0.27, 0.18), Color(0.22, 0.36, 0.14)]
	for i in 6:
		_box(Vector3(-3.75 + i * 1.5, 1.5, 0.5), Vector3(1.46, 3, 0.3), cols[i], 0.15 if i == 3 else 0.75, 0.4 if i in [0, 4] else 0.0)
		var b := get_child(get_child_count() - 1)
		b.name = NAMES[i]
		var f := "res://textures/%s_albedo.png" % tex.get(NAMES[i], "")
		if ResourceLoader.exists(f):
			var m: StandardMaterial3D = (b.get_child(0) as MeshInstance3D).material_override
			m.albedo_texture = load(f); m.uv1_triplanar = true
			if i == 1: m.albedo_color = Color(0.8, 0.7, 0.6)
			if i == 2: m.albedo_color = Color.WHITE
		spots.append([NAMES[i], Vector3(-3.75 + i * 1.5, 1.45, 0.65), Vector3.BACK, b])
	_box(Vector3(-1.5, 0.02, 2.4), Vector3(4, 0.04, 2.4), Color(0.3, 0.45, 0.18), 1.0)
	spots.append(["grass", Vector3(-1.5, 0.04, 2.2), Vector3.UP, get_child(get_child_count() - 1)])
	_box(Vector3(2.5, 0.02, 2.4), Vector3(3.6, 0.04, 2.4), Color(0.55, 0.48, 0.38), 1.0)
	spots.append(["gravel", Vector3(2.5, 0.04, 2.2), Vector3.UP, get_child(get_child_count() - 1)])
	cam.global_position = Vector3(0, 1.9, float(_arg("--fx495-dist", "6.2"))); cam.look_at(Vector3(0, 1.05, 0))
	for c in get_children(): if c is StaticBody3D and c.position.z > 2.9 and c.position.y > 0.5: c.visible = false
	for c in get_children(): if c is DirectionalLight3D and c.shadow_enabled: c.rotation.y += deg_to_rad(float(_arg("--fx496-sun", "150")))   # the panels in the sun
	feel = load("res://scripts/systems/weapon_feel.gd").new()
	var arms := Arms.new(); add_child(arms)
	Game.combat = arms; Game.player = null
	add_child(feel)
	feel.set_process(true)
	if OS.get_cmdline_user_args().has("--fx496-cost"): _cost6.call_deferred()

func _hit(s: Array, kind: String, off := Vector3.ZERO) -> void:
	var p: Vector3 = s[1] + off; var n: Vector3 = s[2]
	feel._surf_cache[s[3].get_instance_id()] = s[0]
	H381._own[s[3].get_instance_id()] = ""; I336._cache[s[3].get_instance_id()] = s[0]
	feel.impact(p, n, s[3], "arc_lancer", kind, 1)
	FX.sparks(p, Color(0.6, 0.98, 1.0), H381.spark_n(3 if kind == "pellet" else 8, p), 4)

func _fire(kind: String) -> void:
	match kind:
		"bolt": for s in spots: X._frame = -1; _hit(s, "bolt")
		"wrench": for s in spots: X._frame = -1; X.wrench(s[1], s[2], s[0], false, s[3])
		"lance": for s in spots: X._frame = -1; _hit(s, "lance")
		"pellet": for s in spots: for i in 6: X._frame = -1 if i % 3 == 0 else X._frame; _hit(s, "pellet", Vector3(cos(i * 2.4), sin(i * 2.4) if s[2].z > 0.5 else 0.0, 0.0) * 0.07 * (i + 1))

func _cost6() -> void:
	var a := Mark.new(); a.process_priority = -100000; add_child(a)
	var z := Mark.new(); z.process_priority = 100000; add_child(z)
	for i in 60: await get_tree().process_frame
	var calls := {true: [], false: []}; var fr := {true: [], false: []}; var ems := {true: 0, false: 0}
	for r in 46:
		var on := r % 2 == 0
		X.ON = on
		await get_tree().physics_frame
		var t0 := Time.get_ticks_usec()
		for i in 4:
			X._frame = -1
			for s in spots.slice(0, 6): if s[0] != "scrap": X._frame = -1; _hit(s, "bolt", Vector3(i * 0.2 - 0.3, i * 0.3 - 0.5, 0))
		calls[on].append((Time.get_ticks_usec() - t0) / 1000.0)
		if r > 6: ems[on] = FX.get_children().filter(func(c): return c is CPUParticles3D and c.emitting).size()
		var sum := 0.0
		for f in 40:
			await get_tree().process_frame
			if f > 0: sum += (z.at - a.at) / 1000.0
		fr[on].append(sum / 39.0)
		for f in 40: await get_tree().process_frame
	for on in [true, false]:
		var c: Array = calls[on].slice(3); var w: Array = fr[on].slice(3); c.sort(); w.sort()
		print("[fx496-cost] %s: 20 hits, %d emitters | calls median %.2f p95 %.2f ms | frame after median %.3f p95 %.3f ms" % ["on " if on else "off", ems[on], c[c.size() / 2], c[int(c.size() * 0.95)], w[w.size() / 2], w[int(w.size() * 0.95)]])
	print("[fx496-cost] ", X.stats)
	get_tree().quit()
