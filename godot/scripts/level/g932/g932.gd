extends RefCounted
## g932 (`--no-g932` = as before; PC only): shapes you could look into, or straight through.
##   inside out   some turned shapes were drawn from the top down, so only their far inner wall showed: the market's pots and
##                spice jars (both stalls' models), the lamp hoods in the market, on the docks and in the streets, the fish on
##                the stalls, the foot ring of the vent stacks, the caps of the mast's insulators
##   see-through  the brass bell at the pier had no inside, the tipped parasols no underside to
##                their foot, the knob on the glass dome none to be seen from inside
## Same shapes, places, sizes and materials. Found by rays from 2,737 spots a player can stand on.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g932") and Device.tier() == "pc" and not Device.lite()

## model -> the surfaces that hold jars; their other parts are the right way out
const JARS := { mk_spice_shelf = [4, 9, 10], mk_stall_pots = [4, 5, 6, 7] }

## a profile of [radius, height] points written from the top down, the way that puts its outside out
static func up(line: Array) -> Array:
	if not ON: return line
	var out := line.duplicate(); out.reverse(); return out

## the same for Look501's flat lists: radius, height, radius, height...
static func up_flat(line: Array) -> Array:
	if not ON: return line
	var out := []
	for i in range(line.size() - 2, -1, -2): out.append(line[i]); out.append(line[i + 1])
	return out

## market_look.gd kit(): surface `s` of model `path` before it is committed. A part that is inside out gets its outside; what
## was there stays as its inner wall, which shows through the open mouth.
static func jars(path: String, s: int, st: SurfaceTool) -> SurfaceTool:
	if not ON or not s in JARS.get(path.get_file().get_basename(), []): return st
	var arr := st.commit_to_arrays()
	var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] else PackedInt32Array(range(pts.size()))
	var part := _parts(pts, idx)
	var mid := {}; var num := {}; var vol := {}
	for i in pts.size(): mid[part[i]] = mid.get(part[i], Vector3.ZERO) + pts[i]; num[part[i]] = num.get(part[i], 0) + 1
	for t in range(0, idx.size(), 3):
		var p: int = part[idx[t]]; var c: Vector3 = mid[p] / num[p]
		vol[p] = vol.get(p, 0.0) - (pts[idx[t]] - c).dot((pts[idx[t + 1]] - c).cross(pts[idx[t + 2]] - c))
	var out := SurfaceTool.new(); out.begin(Mesh.PRIMITIVE_TRIANGLES)
	var uv = arr[Mesh.ARRAY_TEX_UV]; var col = arr[Mesh.ARRAY_COLOR]; var tang = arr[Mesh.ARRAY_TANGENT]
	for t in range(0, idx.size(), 3):
		for side in (2 if vol[part[idx[t]]] < 0.0 else 1):
			for k: int in ([0, 1, 2] if side == 0 else [0, 2, 1]):
				var i := idx[t + k]
				if col: out.set_color(col[i])
				if uv: out.set_uv(uv[i])
				if tang: out.set_tangent(Plane(tang[i * 4], tang[i * 4 + 1], tang[i * 4 + 2], tang[i * 4 + 3]))
				out.set_normal(nrm[i] if side == 0 else -nrm[i]); out.add_vertex(pts[i])
	out.index()
	return out

## which connected part each corner belongs to (corners in the same place are joined)
static func _parts(pts: PackedVector3Array, idx: PackedInt32Array) -> PackedInt32Array:
	var first := {}; var up_to := PackedInt32Array(range(pts.size()))
	for i in pts.size():
		var at := Vector3i(pts[i] * 2000.0)
		if first.has(at): up_to[i] = first[at]
		else: first[at] = i
	var changed := true
	while changed:
		changed = false
		for t in range(0, idx.size(), 3):
			var low := mini(up_to[up_to[idx[t]]], mini(up_to[up_to[idx[t + 1]]], up_to[up_to[idx[t + 2]]]))
			for k in 3:
				var i := idx[t + k]
				if up_to[i] != low or up_to[up_to[i]] != low: up_to[up_to[i]] = low; up_to[i] = low; changed = true
	for i in pts.size():
		while up_to[i] != up_to[up_to[i]]: up_to[i] = up_to[up_to[i]]
	return up_to
