extends RefCounted
## uv567 (2026-12-22, `--no-uv567` = off; PC Forward+ only, through img496): the big machines stop looking blurry.
## One 512 or 1024 px picture covers a whole crane, ship or furnace, so these show 7 to 65 texture pixels a metre where
## the floors show 128 to 512 (measured on every triangle of the built level). That reads as a smear out to 60 m, and
## img496's fine layer only covers 20 kinds of small prop within 12 m. Here the machines get the same layer at their own
## scale: welded plates with seams, rivets and rain streaks, seen out to 40 to 70 m. It averages to no change, so colours stay.
## Same models, same materials (scripts still read the original), one more 512 px picture drawn in code.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-uv567")
const PX := 512

## albedo file starts with -> [texture, shade, bump, gloss, tile m, sharpen, drift], where it fades out (m), second pass
const SETS := {
	"freighter_": {"look": ["plate", 0.75, 0.55, 0.4, 5.0, 1.3, 0.0], "range": Vector2(35, 70), "two": 0.0},
	"airship_": {"look": ["plate", 0.6, 0.45, 0.35, 5.0, 1.3, 0.0], "range": Vector2(35, 70), "two": 0.0},
	"shuttle_": {"look": ["plate", 0.6, 0.45, 0.35, 4.0, 1.3, 0.0], "range": Vector2(30, 60), "two": 0.0},
	"jib_crane_": {"look": ["plate", 0.75, 0.55, 0.4, 3.0, 1.3, 0.0], "range": Vector2(30, 60), "two": 0.0},
	"dock_crane_": {"look": ["plate", 0.75, 0.55, 0.4, 3.0, 1.3, 0.0], "range": Vector2(30, 60), "two": 0.0},
	"smelter_": {"look": ["plate", 0.8, 0.6, 0.4, 3.5, 1.0, 0.0], "range": Vector2(30, 60), "two": 0.0},
	"fuel_tanks_": {"look": ["plate", 0.65, 0.5, 0.35, 3.0, 1.0, 0.0], "range": Vector2(25, 50), "two": 0.0},
	"truss_": {"look": ["paint", 0.35, 0.3, 0.35, 1.6, 0.7, 0.0], "range": Vector2(25, 50), "two": 0.8},
	"pipes_": {"look": ["paint", 0.25, 0.3, 0.35, 0.9, 0.7, 0.0], "range": Vector2(14, 30), "two": 0.8},
	"tea_house_": {"look": ["grit", 0.08, 0.2, 0.25, 0.9, 0.7, 0.0], "range": Vector2(16, 35), "two": 0.8},
}

## the file a drawn picture is remembered by (load244 redraws it when that file changes)
static func src(kind: String, other: String) -> String: return "res://scripts/level/uv567/uv567.gd" if kind == "plate" else other
static func kinds() -> Array: return ["plate"] if ON else []

static func pick(file: String) -> String:
	if ON and file != "": for k: String in SETS: if file.begins_with(k): return k
	return ""

static func tune(m: ShaderMaterial, set_: String) -> void:
	if not SETS.has(set_): return
	m.set_shader_parameter("d_range", SETS[set_].range); m.set_shader_parameter("d_two", SETS[set_].two)
	m.set_shader_parameter("d_edge", 1.6)

## img496 leaves everything under Panic out (far traffic); the evacuation shuttle there stands beside the player
static func near(n: Node, stack: Array[int]) -> void:
	var e := n.get_node_or_null("Evac") if ON else null
	if e: stack.append(e.get_instance_id())

## Welded plates: height into `h`, shade into `sh`. Three courses with staggered joints, a rivet row inside every seam,
## each plate a touch lighter or darker, dirt running down from the seams (row 0 is the bottom), grain over all.
static func plate(h: PackedFloat32Array, sh: PackedFloat32Array, grain: PackedByteArray, fine: PackedByteArray) -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 567
	var rows := [0, 176, 330, PX]
	var run := PackedFloat32Array(); run.resize(PX)
	for x in PX: run[x] = maxf(0.0, fine[x + PX * 7] / 255.0 - 0.42) * 1.6
	for r in 3:
		var y0: int = rows[r]; var y1: int = rows[r + 1]
		var cuts := [rng.randi_range(20, 110), rng.randi_range(190, 270), rng.randi_range(350, 440)]
		for c in 3:
			var x0: int = cuts[c]; var x1: int = cuts[(c + 1) % 3] + (PX if c == 2 else 0)
			var tone := rng.randf_range(-0.07, 0.07)
			for y in range(y0, y1):
				for xx in range(x0, x1):
					var i := y * PX + xx % PX
					var ex := minf(xx - x0, x1 - 1 - xx); var ey := minf(y - y0, y1 - 1 - y); var e := minf(ex, ey)
					var g := grain[i] / 255.0 - 0.5; var f := fine[i] / 255.0 - 0.5
					var s := tone + g * 0.13 + f * 0.06; var t := g * 0.12 + f * 0.12
					if e < 2.0: s -= 0.34; t -= 0.55
					elif e < 4.0: s += 0.06
					s -= run[xx % PX] * 0.28 * exp(-(y1 - 1 - y) / 38.0)      # what the rain washes out of the seam above
					# rivets, 9 px inside the edges, 22 px apart
					for a: Vector2 in [Vector2(xx - x0, ey), Vector2(y - y0, ex)]:
						var u := Vector2(fposmod(a.x, 22.0) - 11.0, a.y - 9.0); var d := u.length()
						if d < 3.2: t += 0.42 * sqrt(1.0 - d * d / 10.3); s += 0.05
						elif d < 4.6: s -= 0.12
					sh[i] = s; h[i] = t
