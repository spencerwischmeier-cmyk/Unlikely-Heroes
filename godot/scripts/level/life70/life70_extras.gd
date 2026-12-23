extends Node3D
## life70 sky and landings: calm-time sky traffic passing close to the routes (a few sky cars on long lanes and one slow
## blimp, hidden while the city panics because the panic has its own traffic), gull flocks circling the cableway and
## the balloon line (they ignore the panic), and flags on the route landings. All scenery, no bodies; the traffic and
## the flocks sleep when Vesk is far. Phones get fewer cars and one flock. Off with `--no-life70-sky`
## (`--life70-calm` / `--life70-panic` force the traffic state).

const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const Device := preload("res://scripts/device.gd")
const S83 := preload("res://scripts/level/snd83/snd83.gd")
const Props := preload("res://scripts/level/life/life_props.gd")

# a lane: from, to, speed (m/s), model scale length (m)
const LANES := [
	[Vector3(-170, 16, 30), Vector3(150, 16, 30), 13.0],
	[Vector3(150, 22, -22), Vector3(-170, 22, -22), 10.0],
	[Vector3(35, 15, 170), Vector3(35, 15, -170), 12.0],
	[Vector3(-42, 12, -170), Vector3(-42, 12, 150), 11.0],
]
const FLAGS := [[Vector3(82, 4, -14.5), Color(0.2, 0.62, 0.78)], [Vector3(92.5, 6, -44.5), Color(0.95, 0.72, 0.2)],
	[Vector3(12.5, 8, -55.5), Color(0.9, 0.32, 0.28)], [Vector3(36.8, 3, -52.5), Color(0.95, 0.72, 0.2)],
	[Vector3(-16.5, 0, -109.5), Color(0.9, 0.32, 0.28)], [Vector3(16.5, 0, -109.5), Color(0.2, 0.62, 0.78)]]
const L764 := preload("res://scripts/level/l764/l764.gd")
const FLOCKS := [[Vector3(-27, 12, -40), 9.0, 1.0], [Vector3(58, 10, -34), 10.0, -0.8]]

var cars: Array = []
var gulls: Array = []
var flags: Array = []
var t := 0.0
var calm := true
var _chk := 0.0
var _force := ""
var _panic: Node
var _step := 0

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--life70-calm"): _force = "calm"
	if args.has("--life70-panic"): _force = "panic"
	process_priority = 5

func _make_cars() -> void:
	# Phones skip sky cars and blimp: beta pass 11 saw the phone heap step from 300 to 360 MB with them.
	if Device.phone(): return
	var n := Device.scale(4, 2)
	var models := [["res://models/panic/skycar.glb", 4.4], ["res://models/panic/skycar.glb", 4.4], ["res://models/panic/skycar.glb", 4.4], ["res://models/panic/skycar.glb", 4.4]]
	for i in n:
		var ln: Array = LANES[i]
		var node := _load(models[i][0], models[i][1])
		if node == null: continue
		add_child(node)
		cars.append({n = node, a = ln[0], b = ln[1], sp = ln[2], u = float(i) * 0.37 + 0.1, hover = float(i), yo = -PI / 2.0})
	var bl := _load("res://models/dockskit/dk_blimp.glb", 15.0)
	if bl != null:
		preload("res://scripts/level/stall584/stall584.gd").fit(bl, "dk_blimp")
		add_child(bl)
		cars.append({n = bl, a = Vector3(-175, 26, -62), b = Vector3(175, 26, -62), sp = 2.6, u = 0.62, hover = 3.0, yo = 0.0})

func _load(path: String, length: float) -> Node3D:
	if not ResourceLoader.exists(path): return null
	var sc: PackedScene = load(path)
	if sc == null: return null
	var holder := Node3D.new()
	var m: Node3D = sc.instantiate(); holder.add_child(m)
	var box := AABB(); var first := true
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bb: AABB = (mi as MeshInstance3D).get_aabb()
		box = bb if first else box.merge(bb); first = false
	var big := maxf(box.size.x, box.size.z)
	if big > 0.01: m.scale = Vector3.ONE * (length / big)
	holder.visible = false
	return holder

func _make_flocks() -> void:
	var s := SphereMesh.new(); s.radius = 0.5; s.height = 1.0; s.radial_segments = 8; s.rings = 4
	var wing := BoxMesh.new(); wing.size = Vector3(0.7, 0.025, 0.28)
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.93, 0.93, 0.9); mat.roughness = 0.9
	for fi in Device.scale(2, 1):
		var fl: Array = FLOCKS[fi]
		for k in 3:
			var n := Node3D.new(); add_child(n)
			var body := MeshInstance3D.new(); body.mesh = s; body.material_override = mat; body.scale = Vector3(0.22, 0.2, 0.5); n.add_child(body)
			var ws := []
			for sd in [-1, 1]:
				var piv := Node3D.new(); piv.position = Vector3(0.1 * sd, 0.05, 0); n.add_child(piv)
				var w := MeshInstance3D.new(); w.mesh = wing; w.material_override = mat; w.position = Vector3(0.35 * sd, 0, 0); piv.add_child(w)
				ws.append(piv)
			preload("res://scripts/level/drop536/drop536.gd").gull(body, [ws[0].get_child(0), ws[1].get_child(0)])   # drop536
			n.visible = false
			gulls.append({n = n, wl = ws[0], wr = ws[1], c = (fl[0] as Vector3) + L764.up("g%d" % fi), r = fl[1] * (0.85 + 0.15 * k), dir = fl[2], ph = k * 2.1 + fi, ys = k * 0.9})

func _make_flags() -> void:
	for f in FLAGS:
		var root := Node3D.new(); add_child(root); root.position = f[0]; root.rotation.y = 0.4 + f[0].x * 0.05 if not Props.F690.ON else Props.F690.yaw()
		root.add_child(Props.pole())
		var fl := Props.flag(f[1]); fl.position = Vector3(0.68, 3.2, 0); root.add_child(fl)
		root.visible = false
		flags.append(root)

## snd83: a car whooshes by when it comes within 30 m (once per pass), the blimp drones when it is within 70 m
func _car_sound(c: Dictionary, p: Vector3, pp: Vector3, dt: float) -> void:
	c.sc = c.get("sc", 0.0) - dt
	if c.sc > 0.0: return
	var big: bool = c.sp < 5.0
	var d := p.distance_to(pp)
	if d < (70.0 if big else 30.0):
		c.sc = 30.0 if big else 14.0
		S83.at("s83_blimp_drone" if big else "s83_skycar_pass", p, -6.0 if big else -5.0, 75.0, 1.0, 0.04)

func _calm_now() -> bool:
	if _force != "": return _force == "calm"
	if _panic == null or not is_instance_valid(_panic): _panic = get_parent().get_node_or_null("Panic") if get_parent() else null
	if _panic != null:
		if not (_panic as Node3D).visible: return true
		if _panic.get("calm"): return true
		return false
	return true

func _process(dt: float) -> void:
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl): return
	# build a little at a time once the game is running (one step per frame; the load stays spread out)
	if _step < 3:
		if t < 1.5: t += dt; return
		match _step:
			0: _make_cars()
			1: _make_flocks()
			2: _make_flags()
		_step += 1; return
	dt = F887.cap(dt); t += dt
	var pp := pl.global_position
	_chk -= dt
	if _chk <= 0.0: _chk = 0.7; calm = _calm_now()
	for c in cars:
		var n: Node3D = c.n
		var len_: float = (c.a as Vector3).distance_to(c.b)
		c.u = fmod(c.u + c.sp * dt / len_, 1.0)
		var p: Vector3 = (c.a as Vector3).lerp(c.b, c.u)
		p.y += sin(t * 0.7 + c.hover) * 0.5
		var show := calm and p.distance_to(pp) < 150.0
		if n.visible != show: n.visible = show
		if show:
			_car_sound(c, p, pp, dt)
			n.position = p
			var d: Vector3 = (c.b as Vector3) - (c.a as Vector3)
			n.rotation = Vector3(0, atan2(d.x, d.z) + PI + float(c.yo), sin(t * 0.9 + c.hover) * 0.06)
	for g in gulls:
		var n: Node3D = g.n
		var c: Vector3 = g.c
		var show := Vector2(c.x - pp.x, c.z - pp.z).length() < 90.0
		if n.visible != show: n.visible = show
		if not show: continue
		var a: float = t * 0.45 * g.dir + g.ph
		n.position = c + Vector3(cos(a) * g.r, sin(t * 0.6 + g.ph) * 1.4 + g.ys, sin(a) * g.r)
		n.rotation.y = atan2(-sin(a) * g.dir, cos(a) * g.dir)
		var w := 0.45 * sin(t * 7.0 + g.ph) + 0.15
		(g.wl as Node3D).rotation.z = w; (g.wr as Node3D).rotation.z = -w
		n.rotation.z = 0.15 * g.dir
		g.cry = g.get("cry", 2.0 + g.ph) - dt   # snd83: a gull cry now and then, throttled by a global gap
		if g.cry <= 0.0:
			g.cry = randf_range(7.0, 16.0)
			S83.at("gull_call", n.global_position, -17.0, 45.0, 3.0, 0.1)
	for f in flags:
		var show := (f as Node3D).global_position.distance_to(pp) < 70.0
		if (f as Node3D).visible != show: (f as Node3D).visible = show
