extends RefCounted
## l764 (2026-12-23, PC only, `--no-l764` = off): nothing in the air flies through a tower, a platform or a roof. Found by
## following every sky craft and bird for five minutes against the triangles the level really draws (report and tools:
## /mnt/project-files/manager/l764/).
##   ships        sky208's list of solid things has no pieces with a shader of their own, so since the districts' towers got
##                theirs, ships took off inside them. craft452 now asks Pads (below) for a way up that is clear for the ship's
##                whole length; no clear pad out of view: it waits a second. The ships that come home (roam495, atmos497) too.
##   flying cars  the low lane under the islands rose 50 m through the docks' last platform, because its trusses reach down to
##                the lane and craft452 only knew "over": it dips under them. A lane lifted over a tower now also clears what
##                stands on it (craft452._lift_calc).
##   far airships and lanes  sky208 knows the towers' domes and the lighthouses again, and no longer takes atmos510's
##                searchlight beams for walls (all far airships flew 250 m up, over them).
##   flocks       eight of the eighteen went (or would go) through a tower, a mast or a roof; UP lifts each just clear. The five
##                over the far districts (atmos495) were not drawn at all since flock588 gave the birds a new shader: they are back.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l764") and Device.tier() == "pc"

## metres a flock flies higher: docks/sky.gd's six ("d0".."d5"), atmos495's five ("a0".."a4"),
## life70's gulls ("g0") and one circle of the routes' birds ("r1"), both round the cableway's towers
const UP := { d0 = 8.0, d1 = 4.0, d4 = 12.0, a0 = 26.0, a1 = 8.0, a2 = 8.0, a4 = 30.0, g0 = 7.0, r1 = 5.0 }
static func up(flock: String) -> Vector3:
	return Vector3(0, float(UP.get(flock, 0.0)), 0) if ON else Vector3.ZERO


## Where the take-off ships may start: what stands in the sky city, as upright boxes in 40 m cells.
class Pads extends RefCounted:
	const CELL := 40.0
	const TRIES := 16
	const ROOM := 1.0            # m kept from everything
	const SKY := 160.0           # above every tower
	const PITCH := 0.67          # how far the nose is up while it climbs (sine; traffic.gd's 0.9 slope)
	var _b: Array = []           # [middle (x, z), its x axis, half x, half z, foot, top]
	var _grid := {}
	var _size := {}              # ship kind -> [half width, half height, half length]
	var _sky208: Node
	var stats := { boxes = 0, held = 0, tries = 0 }

	func _init(L: Node, sky208: Node) -> void:
		_sky208 = sky208
		var sw := L.get_node_or_null("SkyWorld") as Node3D
		if sw == null: return
		for c in sw.get_children():      # the districts' towers and their neighbours: a holder with a model in it
			if not (c is Node3D) or c is GeometryInstance3D or c.get_node_or_null("sky_tower") == null: continue
			var n := c as Node3D
			var b := _box(n)
			# the flags and aerials on the roof stand up to 4 m over it
			_add(Vector2(n.position.x, n.position.z) + _flat(n.basis * Vector3(b.get_center().x, 0, b.get_center().z)), _flat(n.basis.x).normalized(),
				b.size.x * 0.5 * n.basis.x.length(), b.size.z * 0.5 * n.basis.z.length(), n.position.y + b.position.y * n.basis.y.length(), n.position.y + b.end.y * n.basis.y.length() + 4.0)
		for t: Transform3D in sw.get_meta("l764_round", []):      # the city ring: shafts, domes, spires; the lighthouses
			var r := t.basis.x.length(); var h := t.basis.y.length()
			_add(Vector2(t.origin.x, t.origin.z), Vector2.RIGHT, r, r, t.origin.y - h, t.origin.y + h)
		var homes := sw.get_node_or_null("Env402_sky") as Node3D
		if homes:
			for c in homes.get_children():
				if not c.has_meta("xforms"): continue
				for x in (c.get_meta("xforms") as Array):
					var t: Transform3D = homes.transform * (x as Transform3D); var s := t.basis.get_scale()
					if s.y < 1.5 or maxf(s.x, s.z) < 0.35 or s.y > 40.0: continue
					_add(Vector2(t.origin.x, t.origin.z), _flat(t.basis.x).normalized(), s.x * 0.5, s.z * 0.5, t.origin.y - s.y * 0.5, t.origin.y + s.y * 0.5)
		stats.boxes = _b.size()

	static func _flat(v: Vector3) -> Vector2: return Vector2(v.x, v.z)

	static func _box(root: Node3D) -> AABB:
		var b := AABB(); var first := true
		for m in root.find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).mesh == null: continue
			var x := Transform3D.IDENTITY; var p: Node = m
			while p != root: x = (p as Node3D).transform * x; p = p.get_parent()
			var bb: AABB = x * (m as MeshInstance3D).mesh.get_aabb()
			b = bb if first else b.merge(bb); first = false
		return b

	func _add(at: Vector2, ax: Vector2, hx: float, hz: float, foot: float, top: float) -> void:
		var r := Vector2(hx, hz).length()
		for cx in range(floori((at.x - r) / CELL), floori((at.x + r) / CELL) + 1):
			for cz in range(floori((at.y - r) / CELL), floori((at.y + r) / CELL) + 1):
				var k := Vector2i(cx, cz)
				if not _grid.has(k): _grid[k] = PackedInt32Array()
				var l: PackedInt32Array = _grid[k]; l.append(_b.size()); _grid[k] = l
		_b.append([at, ax, hx, hz, foot, top])

	## the highest top of what a ball of radius `r` and half height `hh` at `p` touches, -INF when it touches nothing
	func _touch(p: Vector3, r: float, hh: float) -> float:
		var at := Vector2(p.x, p.z); var best := -INF
		for cx in range(floori((p.x - r) / CELL), floori((p.x + r) / CELL) + 1):
			for cz in range(floori((p.z - r) / CELL), floori((p.z + r) / CELL) + 1):
				for i: int in _grid.get(Vector2i(cx, cz), PackedInt32Array()):
					var b: Array = _b[i]
					if p.y - hh > float(b[5]) or p.y + hh < float(b[4]) or float(b[5]) <= best: continue
					var d: Vector2 = at - (b[0] as Vector2); var ax: Vector2 = b[1]
					var gx := maxf(absf(d.dot(ax)) - float(b[2]), 0.0); var gz := maxf(absf(d.dot(Vector2(-ax.y, ax.x))) - float(b[3]), 0.0)
					if gx * gx + gz * gz < r * r: best = b[5]
		return best

	func _dims(s: Dictionary) -> Array:
		if not _size.has(s.kind):
			var b := _box(s.node)
			_size[s.kind] = [b.size.x * 0.5, b.size.y * 0.5, float(s.len) * 0.5]
		return _size[s.kind]

	## is the ship's way clear from where it is until it is over the city? `home`: it will fly it the other way, down onto its pad
	func clear(traffic: Node, s: Dictionary, home := false) -> bool:
		var d := _dims(s)
		var out: Vector3 = ((s.p2 as Vector3) - (s.p0 as Vector3)) * Vector3(1, 0, 1)
		var along := (out.normalized() + Vector3(0, -0.1 if home else PITCH, 0)) * float(d[2]) * 0.8
		var u: float = minf(s.u, 1.0)
		while u < 0.75:
			var p: Vector3 = traffic._bez(s, u)
			if p.y > SKY: return true
			for k in [-1.0, 0.0, 1.0]:
				var q: Vector3 = p + along * k
				if _touch(q, float(d[0]) + ROOM, d[1]) > -INF: return false
				if _sky208._blocked(q, float(d[0]) + ROOM, d[1]): return false
			u += 0.02
		return true

	## A launch for `s` that is out of view and clear; false when none turned up. `seen`: is a spot in the picture?
	func launch(traffic: Node, s: Dictionary, seen: Callable, home: bool) -> bool:
		for i in TRIES:
			if i > 0: traffic._launch(s); stats.tries += 1
			if seen.call(s.p0): continue
			if stand(traffic, s, home): return true
		stats.held += 1
		return false

	## moves the way of `s` up so that the ship stands on what is under its pad instead of in it; is that way clear?
	func stand(traffic: Node, s: Dictionary, home: bool) -> bool:
		var d := _dims(s)
		var above: float = float(d[1]) + float(d[2]) * (0.1 if home else PITCH)      # its middle over the pad: the tail stays off it as the nose comes up
		var p: Vector3 = s.p0
		var floor_y := p.y - 2.0      # (traffic.gd's pads are 2-4 m over a deck or a tower)
		for k in 3:
			var top := _touch(Vector3(p.x, floor_y + 2.5, p.z), 0.5, 2.0)
			if top <= floor_y: break
			floor_y = top
		# (the decks are full of towers: a ship that comes home moors at a flagpole on a roof, just clear of its tip)
		var by := Vector3(0, floor_y + above + (0.0 if home and floor_y > p.y - 2.0 else ROOM) - p.y, 0)
		s.p0 = p + by; s.p1 = (s.p1 as Vector3) + by; s.p2 = (s.p2 as Vector3) + by
		return clear(traffic, s, home)
