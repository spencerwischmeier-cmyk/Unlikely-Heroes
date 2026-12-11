extends Node
## snd257 stills (dev, `--snd257-shots=<prefix>`, with --no-title --no-bots --no-cutscenes --no-capture and a real renderer): fixed cameras;
## every playing positional emitter near the camera gets a small bright marker where it sits and a flat ring on the deck round it with the
## radius at which its estimated level falls under -48 dBFS (the reach of the sound). Run once with --no-snd257 for the "before" frames.
## `--s257-spots=a,b` picks spots, `--s257-cam=name:ex,ey,ez:tx,ty,tz` adds one.
const SPOTS := {
	"turbine": [Vector3(66.0, 10.0, 24.0), Vector3(77.0, 6.0, 35.0)],
	"mast": [Vector3(8.0, 24.0, -30.0), Vector3(24.0, 22.0, -50.0)],
	"yard": [Vector3(-26.0, 8.0, -98.0), Vector3(-36.0, 2.0, -112.0)],
	"docks": [Vector3(70.0, 24.0, 58.0), Vector3(88.0, 14.0, 38.0)],
}
const Audit := preload("res://scripts/level/snd257/snd257_audit.gd")
var prefix := "s257"
var only := []
var extra := {}
var cam: Camera3D
var mk: Array = []
var _sph: SphereMesh
var _ring: TorusMesh

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--snd257-shots="): prefix = a.substr(15)
		if a.begins_with("--s257-spots="): only = a.substr(13).split(",")
		if a.begins_with("--s257-cam="):
			var p := a.substr(11).split(":")
			extra[p[0]] = [_v(p[1]), _v(p[2])]
	_run.call_deferred()

func _v(s: String) -> Vector3:
	var f := s.split(",")
	return Vector3(float(f[0]), float(f[1]), float(f[2]))

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

## distance at which the estimated level (volume + file loudness + inverse distance + linear max-distance fade) reaches -48 dBFS
func _reach(vol: float, rms: float, unit: float, maxd: float) -> float:
	var lo := 0.5; var hi := maxd
	for i in 24:
		var d := (lo + hi) * 0.5
		var g := minf(unit / d, 1.0) * maxf(0.0, 1.0 - d / maxd)
		var db := vol + rms + linear_to_db(maxf(g, 1e-5))
		if db > -48.0: lo = d
		else: hi = d
	return lo

func _marks(centre: Vector3) -> void:
	for m in mk: m.queue_free()
	mk.clear()
	var A: Node = Audit.new(); A.set_meta("lib", true); add_child(A)
	var ems: Array = A._emitters()
	if _sph == null:
		_sph = SphereMesh.new(); _sph.radius = 0.35; _sph.height = 0.7; _sph.radial_segments = 10; _sph.rings = 5
		_ring = TorusMesh.new(); _ring.inner_radius = 0.985; _ring.outer_radius = 1.0; _ring.rings = 48; _ring.ring_segments = 4
	for e in ems:
		if e.kind != "node" and e.kind != "bed": continue
		var pos: Vector3 = e.pos
		if pos.distance_to(centre) > 70.0 or float(e.vol) < -40.0: continue
		var r := _reach(float(e.vol), A._rms(String(e.sound)), float(e.unit), float(e.maxd))
		var s := MeshInstance3D.new(); s.mesh = _sph
		var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.1, 1.0, 0.9) if e.kind == "node" else Color(1.0, 0.8, 0.1); mat.no_depth_test = true
		s.material_override = mat; s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Game.level.add_child(s); s.global_position = pos; mk.append(s)
		var ring := MeshInstance3D.new(); ring.mesh = _ring
		var rm := StandardMaterial3D.new(); rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.albedo_color = mat.albedo_color; rm.no_depth_test = true
		ring.material_override = rm; ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.scale = Vector3(r, 0.25, r)
		Game.level.add_child(ring); ring.global_position = pos; mk.append(ring)
	A.queue_free()

func _run() -> void:
	while Game.player == null or Game.level == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	await _frames(400)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	cam = Camera3D.new(); cam.fov = 62.0; Game.level.add_child(cam); cam.current = true
	Game.player.visible = false
	Game.player.set_physics_process(false)
	var spots := SPOTS.duplicate()
	spots.merge(extra, true)
	for spot in spots:
		if not only.is_empty() and not only.has(spot) and not extra.has(spot): continue
		var e: Vector3 = spots[spot][0]; var t: Vector3 = spots[spot][1]
		Game.player.global_position = t + Vector3(0, 1.0, 0)
		cam.look_at_from_position(e, t)
		await _frames(90)
		_marks(t)
		await _frames(20)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_png("%s_%s.png" % [prefix, spot])
		print("[snd257] still %s -> %s_%s.png" % [spot, prefix, spot])
	get_tree().quit()
