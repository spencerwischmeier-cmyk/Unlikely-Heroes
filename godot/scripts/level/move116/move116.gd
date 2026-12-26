extends Node
const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
## move116 (2026-12-07, priority 2 "the world comes to life"): gentle motion for existing machines and cloth that stood frozen.
## One cheap updater over a short list (no new nodes, no materials, no instance uniforms, no colliders moved):
##   flags on the flag poles   flutter: a slow yaw wag about the pole, a small droop and a ripple in length
##   small dishes (plaza, mast) slow sweeps, each at its own pace
##   rooftop spring awning     a light flutter in the breeze
##   lamp-post lights          a faint gas-lamp shimmer (a few percent either way)
## Only the visual meshes turn (colliders are separate bodies). Entries more than ~70 m from Vesk sleep (checked 4x a second);
## phones update 30 times a second and cap how many are awake. `--no-move116` leaves it out, `--move116-dump` lists candidates,
## `--move116-log` prints counts, `--move116-shots=<prefix>` takes stills.
const Device := preload("res://scripts/device.gd")
const WAKE := 70.0
var L
var items: Array = []     # { n: Node3D, kind: String, base: Transform3D, ph: float, a: float, s: float }
var awake: Array = []
var t := 0.0
var _scan := 0.0
var _acc := 0.0
static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-move116")

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_collect()
	if args.has("--move116-log"): print("[move116] ", items.size(), " items")
	if args.has("--move116-dump"):
		if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return
		_dump()
	for a in args:
		if a.begins_with("--move116-shots="):
			var Sh = load("res://scripts/level/move116/move116_shots.gd")
			var sh: Node = Sh.new(); sh.name = "Move116Shots"; sh.prefix = a.substr(16); sh.D = self
			get_parent().add_child(sh)

func _add(n: Node, kind: String, a: float, s: float) -> void:
	if n == null or not (n is Node3D): return
	var rng := randf() * TAU
	items.append({ n = n, kind = kind, base = (n as Node3D).transform, ph = rng, a = a, s = s })

func _add_light(l: OmniLight3D) -> void:
	items.append({ n = l, kind = "flicker", base = Transform3D.IDENTITY, ph = randf() * TAU, a = l.light_energy, s = randf_range(0.8, 1.3) })

func _collect() -> void:
	var seen := {}
	for v in L.find_children("flag", "MeshInstance3D", true, false):
		if v.get_parent() and String(v.get_parent().name) == "flag_pole": _add(v, "flag", 0.22, randf_range(1.7, 2.4))
	for v in L.find_children("dish", "MeshInstance3D", true, false):
		if v.get_parent() and String(v.get_parent().name) == "dish_small": _add(v, "scan", 0.7, randf_range(0.12, 0.2))
	for v in L.find_children("*", "OmniLight3D", true, false):
		var q: Node = v.get_parent()
		while q and q != L and String(q.name).rstrip("0123456789") != "lamp_post": q = q.get_parent()
		if q != null and q != L: _add_light(v)
	var aw: Node = L.get_node_or_null("SpringAwning")
	if aw: _add(aw, "flutter", 0.012, 1.7)

func _process(dt: float) -> void:
	if items.is_empty(): return
	t += dt
	_scan -= dt
	if _scan <= 0.0:
		_scan = 0.25
		_refresh()
	if Device.phone():
		_acc += dt
		if _acc < 1.0 / 30.0: return
		dt = _acc; _acc = 0.0
	for it in awake:
		var n: Node3D = it.n
		var b: Transform3D = it.base
		match it.kind:
			"flag":
				# yaw wag about the pole, droop, and the cloth shortening as it snaps
				var w: float = t * float(it.s) + float(it.ph)
				var yaw: float = float(it.a) * (sin(w) + 0.35 * sin(w * 2.3 + 1.0))
				var tr := b
				tr.basis = b.basis * Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, 0.04 * sin(w * 1.3)) * Basis.from_scale(Vector3(1.0 - 0.05 * (0.5 + 0.5 * sin(w * 2.0 + 0.6)), 1, 1))
				n.transform = tr
			"spin":
				n.rotate_object_local(Vector3.UP, dt * float(it.s))
			"scan":
				var tr := b
				tr.basis = b.basis * Basis(Vector3.UP, float(it.a) * sin(t * float(it.s) * TAU * 0.5 + float(it.ph)))
				n.transform = tr
			"flicker":
				# a gas-lamp shimmer: a few percent either way, slow and uneven
				var w2: float = t * float(it.s) + float(it.ph)
				(n as Light3D).light_energy = float(it.a) * (1.0 + 0.05 * sin(w2 * 3.1) + 0.03 * sin(w2 * 7.7 + 1.3))
			"flutter":
				var tr := b
				tr.basis = b.basis * Basis(Vector3.RIGHT, float(it.a) * (sin(t * float(it.s) + float(it.ph)) + 0.4 * sin(t * 4.1)))
				n.transform = tr

func _refresh() -> void:
	awake.clear()
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl): return
	var p := pl.global_position
	var cap := 12 if Device.phone() else 64
	for it in items:
		var n: Node3D = F1167.here(it.n)
		if not is_instance_valid(n): continue
		if n.global_position.distance_squared_to(p) < WAKE * WAKE:
			awake.append(it)
			if awake.size() >= cap: break

func _dump() -> void:
	var snap := {}
	for n in L.find_children("*", "Node3D", true, false): snap[n] = (n as Node3D).transform
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 1.7): return
	var cnt := {}; var tot := {}
	for n in snap:
		if not is_instance_valid(n): continue
		var k := String(n.name).rstrip("0123456789_@")
		tot[k] = tot.get(k, 0) + 1
		if not (n as Node3D).transform.is_equal_approx(snap[n]): cnt[k] = cnt.get(k, 0) + 1
	for k in ["vent_stack","fan","flag","flag_pole","dish","dish_small","antenna","rotor","wind_turbine","dock_crane","jib_crane","DockCrane","MooredBlimp","D_airship","airship","lamp_post","SpringAwning","rope_bridge","D_rope_bridge","cable_spool","BrassGear","React_banner","Airship","CableCar","gondola","DishBeam","relay_dish","dk_blimp","hook","chimney","windmill"]:
		print("M116M ", k, " moving ", cnt.get(k, 0), "/", tot.get(k, 0))
	print("M116M names moving: ", cnt.keys().size())
	var lst := ""
	for k in cnt: lst += k + "(" + str(cnt[k]) + ") "
	print("M116M list ", lst)
	var pat := RegEx.new()
	pat.compile("(?i)crane|hook|chain|conveyor|windmill|rotor|propel|fan|vent|awning|bunting|flag|laundry|banner|cloth|sheet|blimp|airship|boat|lamp|lantern|pennant|sail|turbine|blade|gear|cog|wheel|door|gate|tarp|rope|wire|cable|pulley|belt|dish|radar|antenna|sock|streamer")
	var out := {}
	for n in L.find_children("*", "Node3D", true, false):
		if n is MeshInstance3D or n.get_child_count() > 0:
			if pat.search(String(n.name)):
				var k := String(n.name).rstrip("0123456789_@")
				var par: Node = n.get_parent()
				var e: Array = out.get(k, [])
				e.append("%s %s s=%s p=%s" % [n.get_path().get_name_count(), str(n.global_position.snapped(Vector3(.1,.1,.1))), str(n.get_script() != null), par.name if par else ""])
				out[k] = e
	for k in out: print("M116 ", k, " x", out[k].size(), " e.g. ", out[k][0])
	for nm in ["vent_stack","flag_pole","dish_small","antenna","wind_turbine","dock_crane","D_dock_crane","DockCrane","MooredBlimp","lamp_post","SpringAwning","D_jib_crane","airship"]:
		var nn: Node = L.find_child(nm, true, false)
		if nn == null: continue
		print("M116T ", nm, " ", nn.get_path())
		_tree(nn, 1)
	get_tree().quit()

func _tree(n: Node, d: int) -> void:
	if d > 4: return
	for c in n.get_children():
		var extra := ""
		if c is MeshInstance3D: extra = " mesh=" + str((c.mesh as Mesh).get_aabb().size.snapped(Vector3(.1,.1,.1))) if c.mesh else ""
		print("M116T ", "  ".repeat(d), c.name, " ", c.get_class(), " pos=", (c as Node3D).position.snapped(Vector3(.01,.01,.01)) if c is Node3D else "", extra)
		_tree(c, d + 1)
