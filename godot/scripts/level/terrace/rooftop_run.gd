extends RefCounted
## Rooftop Run: an optional climb over the Market Terrace's shop-houses (run by areas/y_terrace_look.gd in final
## coordinates; needs the market build-up, scripts/level/terrace/market_look.gd).
##   1. Spring awning   The Copper Kettle is shut; its awning has been re-strung tight as a drum on brass coil
##                      springs (green trim, like every bounce pad). Hop the crates onto it and it throws Vesk up
##                      onto the shop-house roofs.
##   2. Broken ladder   From the Kettle's roof deck, a ladder up the taller Bolt & Blossom snaps short of the top:
##                      a double jump comes up just shy of the glowing lip and the ledge grab pulls him over.
##                      A secret cache waits on that roof.
##   3. Lantern Line    A grind line hung with lanterns runs from that roof down across the terrace; a Lucky
##                      Washer hangs over it halfway down. It drops Vesk back in the lane, heading west.
## Dodger notices the awning the first time Vesk walks past (once per save, like the other secrets).
##   --no-rooftop-run   leave it out (the Kettle's awning stays a plain awning)

const TK := preload("res://scripts/level/terrace/tkit.gd")
const M := preload("res://scripts/mats.gd")
const C577 := preload("res://scripts/level/crown577/crown577.gd")   # crown577: shapes of their own on PC
const Sec := preload("res://scripts/level/areas/w_secrets.gd")
const Market := preload("res://scripts/level/terrace/market_look.gd")
const Device := preload("res://scripts/device.gd")

# the Kettle (house c) and Bolt & Blossom (house b) in market_look.gd: centre x, width, roof (collider top)
const KETTLE := Vector3(-66.3, 7.2, 6.2)
const BOLT := Vector3(-60.7, 10.3, 5.0)
const ROOF_Z := Vector2(19.45, 23.85)      # the shop-house colliders run z 19.45..23.85
const AWNING_Y := 2.6
const BOUNCE := 17.5
const RAIL := [Vector3(-60.0, 10.75, 20.4), Vector3(-60.2, 10.6, 23.4), Vector3(-61.0, 9.6, 26.4), Vector3(-63.5, 6.8, 28.2),
	Vector3(-67.5, 3.4, 28.6), Vector3(-71.5, 1.4, 28.6)]
const WASHER := Vector3(-63.5, 7.75, 28.2)

static var _mats := {}
static var line_curve: Curve3D

static func on() -> bool:
	var a := OS.get_cmdline_user_args()
	return Market.on() and not a.has("--no-rooftop-run")

static func _glow_green() -> Material:
	if not _mats.has("g"): _mats["g"] = M.glow(Color(0.5, 1.0, 0.6), 2.2)
	return _mats["g"]

static func build(L: Node3D) -> void:
	var live = Sec.Live.new(); live.name = "RooftopRun"; L.add_child(live)
	_spring_awning(L)
	_roof_decks()
	_ladder()
	Sec._cache(L, live, "kettle_roof", Vector3(-62.3, BOLT.y, 20.4), -PI / 2)
	_lantern_line(L)
	live.lines.append({ pos = Vector3(-66.3, 0, 28.0), r = 4.5, key = "kettle", text = "The Kettle's awning is strung tight as a drum. Bet it'd bounce you clean onto the roofs!" })
	L.debug_spots["terrace_roofs"] = [Vector3(-65.6, 0.1, 30.0), PI]

# ------------------------------------------------------------------ 1. the spring awning
static func _spring_awning(L: Node3D) -> void:
	# the plain awning from the build-up goes; this one replaces it
	var old := L.find_child("Market_houses_mk_awning_teal", true, false)
	if old: (old as Node3D).visible = false
	var x := KETTLE.x
	var front := 25.6
	# the shop is shut: a striped shutter under the awning, solid from the floor up (so a jump can't slip under)
	var mid_z := (ROOF_Z.y + front) / 2
	TK.solid(Vector3(x, AWNING_Y / 2, mid_z), Vector3(3.1, AWNING_Y, front - ROOF_Z.y))
	for i in 7:
		TK.add(TK.box_mesh(), TK.mat("cloth_" + ("teal" if i % 2 == 0 else "cream")), TK.tf(Vector3(x - 1.33 + i * 0.443, 1.15, front - 0.05), Vector3(0.443, 2.3, 0.06)), false)
	TK.add(TK.box_mesh(), TK.mat("brass"), TK.tf(Vector3(x, 0.1, front - 0.04), Vector3(3.1, 0.2, 0.1)), false)
	for s in [-1, 1]:
		TK.add(TK.box_mesh(), TK.mat("wood_dark"), TK.tf(Vector3(x + s * 1.5, AWNING_Y / 2, front - 0.1), Vector3(0.14, AWNING_Y, 0.14)))
	# crates to climb on
	if not C577.crate(TK, Vector3(x + 0.9, 0.45, 26.25), Vector3(0.9, 0.9, 0.9)): TK.block(Vector3(x + 0.9, 0.45, 26.25), Vector3(0.9, 0.9, 0.9), "wood")
	TK.add(TK.box_mesh(), TK.mat("wood_dark"), TK.tf(Vector3(x + 0.9, 0.9, 26.25), Vector3(0.96, 0.06, 0.96)), false)
	if not C577.crate(TK, Vector3(x + 1.85, 0.3, 26.5), Vector3(0.7, 0.6, 0.7), Vector3(0, 0.3, 0)): TK.block(Vector3(x + 1.85, 0.3, 26.5), Vector3(0.7, 0.6, 0.7), "wood", true, Vector3(0, 0.3, 0))
	# the taut canvas: its own node so the bounce squashes it like a pad; one mesh (a surface per material)
	var n := Node3D.new(); n.name = "SpringAwning"; n.position = Vector3(x, AWNING_Y, mid_z); L.add_child(n)
	var mi := MeshInstance3D.new(); mi.mesh = _awning_mesh(front - ROOF_Z.y); n.add_child(mi)
	if not Device.phone():
		var l := OmniLight3D.new(); l.light_color = Color(0.5, 1, 0.6); l.light_energy = 1.2; l.omni_range = 3.5; l.position = Vector3(0, 0.6, 0.6)
		l.distance_fade_enabled = true; l.distance_fade_begin = 35.0; l.distance_fade_length = 10.0
		n.add_child(l)
	# snd: player.gd plays it for this bouncer (a taut-canvas thump, terrace_audio.gd's set; bounce_pad without it)
	L.bouncers.append({ pos = Vector3(x, AWNING_Y, mid_z), power = BOUNCE, node = n, squash = 0.0, snd = "mk_awning_boing" })

## stripes (teal, cream), brass side rails and coil springs, and the green bounce trim, merged into one mesh
static func _awning_mesh(d: float) -> Mesh:
	if _mats.has("awning"): return _mats["awning"]
	var parts := { "cloth_teal": [], "cloth_cream": [], "brass": [], "g": [] }
	var box := TK.box_mesh(); var coil := TorusMesh.new(); coil.inner_radius = 0.12; coil.outer_radius = 0.17; coil.rings = 12 if not C577.ON else 28; coil.ring_segments = 6 if not C577.ON else 8
	for i in 6:
		parts["cloth_teal" if i % 2 == 0 else "cloth_cream"].append([box, TK.tf(Vector3(-1.29 + i * 0.517, -0.03, 0.05), Vector3(0.517, 0.06, d + 0.1))])
	parts.g.append([box, TK.tf(Vector3(0, 0.0, d / 2 + 0.06), Vector3(3.2, 0.08, 0.08))])
	for s in [-1, 1]:
		parts.brass.append([box, TK.tf(Vector3(s * 1.57, -0.01, 0.05), Vector3(0.07, 0.08, d + 0.1))])
		for k in 4: parts.brass.append([coil, TK.tf(Vector3(s * 1.2, -0.16 - k * 0.11, -0.45))])
	var am := ArrayMesh.new()
	for key in parts:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for pt in parts[key]: st.append_from(pt[0], 0, pt[1])
		st.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, _glow_green() if key == "g" else TK.mat(key))
	_mats["awning"] = am
	return am

# ------------------------------------------------------------------ roof decks on the Kettle and Bolt & Blossom
static func _roof_decks() -> void:
	var dz := ROOF_Z.y - ROOF_Z.x
	var cz := (ROOF_Z.x + ROOF_Z.y) / 2
	for h in [KETTLE, BOLT]:
		TK.add(TK.box_mesh(), TK.mat("wood"), TK.tf(Vector3(h.x, h.y - 0.05, cz), Vector3(h.z - 0.1, 0.1, dz - 0.1)))
		for i in int(h.z / 0.6):
			TK.add(TK.box_mesh(), TK.mat("wood_dark"), TK.tf(Vector3(h.x - h.z / 2 + 0.3 + i * 0.6, h.y + 0.005, cz), Vector3(0.04, 0.012, dz - 0.2)), false)
	# rails along the back of the row (behind it is a long drop) and round the outer ends; the street side stays
	# open, a drop back onto the terrace
	var bz := ROOF_Z.x + 0.15
	TK.rail_fence(Vector3(-74.8, KETTLE.y, bz), Vector3(-63.2, KETTLE.y, bz))
	TK.rail_fence(Vector3(-63.2, BOLT.y, bz), Vector3(-58.35, BOLT.y, bz))
	TK.rail_fence(Vector3(-58.35, BOLT.y, bz), Vector3(-58.35, BOLT.y, ROOF_Z.y - 0.1))
	TK.rail_fence(Vector3(-79.85, BOLT.y, bz), Vector3(-74.8, BOLT.y, bz))
	TK.rail_fence(Vector3(-79.85, BOLT.y, bz), Vector3(-79.85, BOLT.y, ROOF_Z.y - 0.1))
	# the Kettle's roof: a little roof garden and a washing line, kept off the run (the east half stays clear)
	var ky := KETTLE.y
	for p in [Vector3(-69.0, ky, 20.0), Vector3(-69.0, ky, 23.3), Vector3(-67.6, ky, 19.9)]:
		TK.add(TK.cyl_mesh(10), TK.mat("pot"), TK.tf(p + Vector3(0, 0.25, 0), Vector3(0.6, 0.5, 0.6)))
		for j in 3: TK.add(TK.sphere_mesh(), TK.mat("blossom" if j == 0 else "leaf"), TK.tf(p + Vector3(cos(j * 2.1) * 0.15, 0.62, sin(j * 2.1) * 0.15), Vector3.ONE * 0.36), false)
		TK.solid(p + Vector3(0, 0.3, 0), Vector3(0.6, 0.6, 0.6))
	for z in [19.8, 23.5]: TK.post(Vector3(-69.2, ky, z), 1.9, 0.05, "wood_dark")
	TK.laundry(Vector3(-69.2, ky + 1.85, 19.8), Vector3(-69.2, ky + 1.85, 23.5), 0.25)
	# Bolt & Blossom's roof: a bench and a lantern post by the line's start
	TK.lantern(Vector3(-59.0, BOLT.y + 2.0, 20.0), 1.0)
	TK.post(Vector3(-59.0, BOLT.y, 20.0), 2.2, 0.06, "brass")

## a ladder up Bolt & Blossom's west wall that snapped a metre short of the top, and a glowing lip to grab
static func _ladder() -> void:
	var wx := BOLT.x - BOLT.z / 2 - 0.08        # just west of the wall face
	var z := 22.9
	var y0 := KETTLE.y
	for s in [-1, 1]:
		TK.add(C577.mesh("stile", TK.box_mesh()), TK.mat("wood_dark"), TK.tf(Vector3(wx, y0 + 1.05, z + s * 0.28), Vector3(0.08, 2.1, 0.08)), false)
	for i in 5:
		TK.add(C577.mesh("rung", TK.box_mesh()), TK.mat("wood"), TK.tf(Vector3(wx, y0 + 0.3 + i * 0.42, z), Vector3(0.06, 0.06, 0.62)), false)
	# the snapped top dangling off one rail
	TK.add(C577.mesh("stile", TK.box_mesh()), TK.mat("wood_dark"), TK.tf(Vector3(wx - 0.1, y0 + 2.35, z - 0.42), Vector3(0.08, 0.7, 0.08), Vector3(0.7, 0, 0)), false)
	TK.add(C577.mesh("rung", TK.box_mesh()), TK.mat("wood"), TK.tf(Vector3(wx - 0.1, y0 + 2.45, z - 0.5), Vector3(0.06, 0.06, 0.5), Vector3(0.7, 0, 0)), false)
	# the lip: a brass rail with a warm glow strip along the roof edge
	var cz := (ROOF_Z.x + ROOF_Z.y) / 2
	TK.add(TK.box_mesh(), TK.mat("brass"), TK.tf(Vector3(wx + 0.02, BOLT.y - 0.06, cz), Vector3(0.12, 0.12, ROOF_Z.y - ROOF_Z.x)), false)
	TK.add(TK.box_mesh(), TK.mat("lantern"), TK.tf(Vector3(wx - 0.02, BOLT.y - 0.16, cz), Vector3(0.05, 0.05, ROOF_Z.y - ROOF_Z.x - 0.3)), false)
	TK.lantern(Vector3(wx - 0.35, BOLT.y - 0.6, z + 0.7), 0.8, "lantern_red")

# ------------------------------------------------------------------ 3. the Lantern Line
static func _lantern_line(L: Node3D) -> void:
	var ri: int = L.rail(RAIL)
	line_curve = L.rails[ri].curve        # terrace_audio.gd jingles the lanterns while Vesk rides this one
	# lanterns hung under the line, a brass stop at its top end
	var len := 0.0
	for i in RAIL.size() - 1: len += (RAIL[i + 1] as Vector3).distance_to(RAIL[i])
	var n := int(len / 2.2)
	for i in n:
		var u := (i + 0.5) / n
		var seg := u * (RAIL.size() - 1)
		var k := mini(int(seg), RAIL.size() - 2)
		var p: Vector3 = (RAIL[k] as Vector3).lerp(RAIL[k + 1], seg - k)
		TK.add(TK.cyl_mesh(5), TK.mat("rope"), TK.tf(p + Vector3(0, -0.3, 0), Vector3(0.03, 0.45, 0.03)), false)
		TK.lantern(p + Vector3(0, -0.72, 0), 0.75, ["lantern", "lantern_teal", "lantern_red"][i % 3])
	TK.add(TK.cyl_mesh(10), TK.mat("brass"), TK.tf(RAIL[0] + Vector3(0, -0.4, -0.2), Vector3(0.3, 0.9, 0.3)))
	L.pickup_spots.append({ kind = "washer", id = "sec_lantern_line", pos = WASHER })

# ------------------------------------------------------------------ traversal cases (final coordinates)
static func traversal_cases() -> Dictionary:
	var cz := (ROOF_Z.x + ROOF_Z.y) / 2
	var dz := ROOF_Z.y - ROOF_Z.x
	var kettle_roof := Rect2(KETTLE.x - KETTLE.z / 2, ROOF_Z.x, KETTLE.z, dz)
	var bolt_roof := Rect2(BOLT.x - BOLT.z / 2, ROOF_Z.x, BOLT.z, dz)
	# run at the shut Kettle, double jump onto the awning; it throws him up, keep pushing in onto the roof
	var bounce := [[0.0, "move_forward", true], [0.04, "jump", true], [0.3, "jump", false], [0.4, "jump", true], [0.55, "jump", false], [2.6, "move_forward", false]]
	# from the Kettle's roof, double jump at Bolt & Blossom's wall: the ledge grab pulls him over the lip
	var grab := [[0.0, "move_forward", true], [0.04, "jump", true], [0.3, "jump", false], [0.36, "jump", true], [0.5, "jump", false], [1.0, "move_forward", false]]
	# walk onto the line's top end and ride it down into the lane
	var line := [[0.0, "move_forward", true], [0.8, "move_forward", false]]
	return {
		terrace_awning_bounce = [Vector3(KETTLE.x, 0.1, 30.0), PI, bounce, KETTLE.y, kettle_roof, true, 3.5],
		terrace_roof_ledge = [Vector3(KETTLE.x + 1.6, KETTLE.y + 0.1, 22.9), PI / 2, grab, BOLT.y, bolt_roof, true, 3.0],
		terrace_lantern_line = [Vector3(RAIL[0].x, BOLT.y + 0.1, ROOF_Z.x + 0.35), 0.0, line, 0.0, Rect2(-82, 25, 16, 8), true, 5.0, ["washer:sec_lantern_line"]],
	}
