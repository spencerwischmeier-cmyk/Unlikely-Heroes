extends RefCounted
## sil286 (`--no-sil286` leaves it out): enemies stand out from the scenery. The probe (sil286_probe.gd: the real fight
## camera in every level 1 fight, each frame drawn with and without the enemies) found light-painted rollers and hornets
## melting into bright backdrops (sunlit Market Terrace tiles, the Roof Gardens' pale walls and sky, Pier concrete) and the
## dark Tin Hornet into dark steel (the Crane Yard gate gantry). rim124's light-catching rim only ever adds light, and only
## where the sun reaches; a fixed dark or pale edge (tried first) helped as often as it hurt, since the backdrop changes.
## So each enemy livery material (the per-bot copies enemy.gd makes in _collect) gets a second pass (sil286_edge.gdshader)
## that reads the drawn frame at the outline: where the enemy and the backdrop just outside it are close in value, a band
## pushes the outline darker (bright backdrop) or lighter (dark backdrop); elsewhere it does nothing. No new meshes,
## lights or textures; no change to Vesk, the grade, tonemap or glow; static, so reduce-flash has nothing to dim. The Crane
## Bot is left as it is (it never blended in the probe). PC only for now: off on phones (it reads the screen copy).
static var off: bool = OS.get_cmdline_user_args().has("--no-sil286") or preload("res://scripts/device.gd").phone()
const SHADER := preload("res://scripts/level/sil286/sil286_edge.gdshader")
static var _mats: Array = []      # WeakRefs of the materials given an edge (the probe toggles them for its A/B frames)
static var live := true
const K := 0.9         # the band's opacity at most (sil286_edge.gdshader)
const W := 0.5         # where the band starts, in 1 - N.V (higher = thinner)
static var _k := K
static var _w := W
static var _shared: ShaderMaterial
static var _tuned := false

static func edge(m: StandardMaterial3D) -> void:
	if off or m == null or m.next_pass != null: return
	# livery only: not a glow ball, a see-through shell or a billboard (an edge on those reads as a dark smudge)
	if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED: return
	if not _tuned:
		_tuned = true
		for a in OS.get_cmdline_user_args():     # (dev tuning)
			if a.begins_with("--sil286-k="): _k = float(a.substr(11))
			if a.begins_with("--sil286-w="): _w = float(a.substr(11))
	if _shared == null:     # one material for every bot: it reads only the screen
		_shared = ShaderMaterial.new(); _shared.shader = SHADER
		_shared.set_shader_parameter("k", _k); _shared.set_shader_parameter("w", _w)
		_shared.set_shader_parameter("dbg", OS.get_cmdline_user_args().has("--sil286-dbg"))
	m.next_pass = _shared
	_mats.append(weakref(m))

## dev: draw the edge or not on every enemy material that has one (sil286_probe's before/after frames)
static func set_live(on: bool) -> void:
	live = on
	var keep: Array = []
	for w in _mats:
		var m = w.get_ref()
		if m == null: continue
		keep.append(w)
		(m as StandardMaterial3D).next_pass = _shared if on else null
	_mats = keep
