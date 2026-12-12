extends Node
## vis243: visual pass 3 items B and E (Spencer-approved). `--no-vis243` = off (areas/zz..._vis243.gd); `--no-vis243-rail`,
## `--no-vis243-gantry` skip one.
##  B) "the beacon is a solid gold/white blade at player height" (stills 04, y04): it is not the beacon (the beacon is off at that
##     spot; hiding its shaft changes nothing). It is the Scrapline viaduct grind rail (level_skyharbor.gd rail(): a silver tube
##     with an emissive amber glow tube, rising from (0,0.6,47) to (0,6.5,95)). It passes ~1.2 m over the camera at the still's
##     spot, so the 3.0-energy glow (bloom on Forward+) fills ~90 px as a white blade. Fix: the glow tube dims while the camera
##     is within 6 m of the rail, back to full by 12 m (rails stay exactly as they were for gameplay and from a distance).
##  E) freight gangway gantries (z 5 and -43.5): the lettering that faces the player coming up the gangway (DOCK PLAZA at z 5.1,
##     CHECKPOINT 7 at z -43.4) sits 0.1 m behind the kit's maintenance grating (plate at y 5.25, z -0.4..-1.1 local, rail at 6.2), so
##     from eye height the grating hides it and only the navy board shows (same in gl_compatibility and Forward+). The kit's green
##     board faced the yard, so players walking north (the usual way) always got that blocked back. routes_look.gd now yaws both
##     gantries 0 (green face + lettering toward the plaza side); the south-facing back labels (for the walk home) move 1.2 m
##     toward the viewer, in front of the grating and rail.
var L: Node3D
var _mats: Array = []   # [material, base energy]
var _t := 0.0
var _a := OS.get_cmdline_user_args()

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	while Game.level == null or Game.player == null:
		if not is_inside_tree(): return
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 20:
		if not is_inside_tree(): return
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not _a.has("--no-vis243-gantry"):
		var t := 0.0
		while t < 10.0:
			if not is_inside_tree() or Game.level == null or not is_instance_valid(Game.level): return
			_gantry()
			if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.5): return
			t += 0.5
	set_process(not _a.has("--no-vis243-rail"))

const B299 := preload("res://scripts/level/boot299/boot299.gd")   # boot299: kept node lists instead of a whole-level search every 0.5 s (--no-boot299)
func _gantry() -> void:
	for l in (B299.kept(Game.level, "label") if B299.ON else Game.level.find_children("*", "Label3D", true, false)):
		var lb := l as Label3D
		if lb.has_meta("vis243") or lb.get_parent() is Label3D: continue
		var p := lb.global_position
		if absf(p.x + 6.0) > 0.2 or absf(p.y - 5.7) > 0.2: continue
		if not ((lb.text == "DOCK PLAZA" and absf(p.z - 4.9) < 0.3) or (lb.text == "CHECKPOINT 7" and absf(p.z + 43.6) < 0.3)): continue
		if lb.global_basis.z.z > -0.5: continue   # only the one facing south (-z)
		lb.set_meta("vis243", true)
		lb.global_position = p + lb.global_basis.z * 1.2

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.1
	var cam := get_viewport().get_camera_3d()
	if cam == null or Game.level == null or not "rails" in Game.level: return
	var cp := cam.global_position
	for r in Game.level.rails:
		var g = r.get("glow")
		if not (g is StandardMaterial3D) or r.get("curve") == null or r.get("path") == null: continue
		var m := g as StandardMaterial3D
		if not m.has_meta("vis243_e"): m.set_meta("vis243_e", m.emission_energy_multiplier)
		var base: float = m.get_meta("vis243_e")
		var path: Path3D = r.path
		var d := 99.0
		if path.is_inside_tree():
			var lp: Vector3 = path.global_transform.affine_inverse() * cp
			d = (r.curve as Curve3D).get_closest_point(lp).distance_to(lp)
		m.emission_energy_multiplier = base * lerpf(0.2, 1.0, smoothstep(6.0, 12.0, d))
