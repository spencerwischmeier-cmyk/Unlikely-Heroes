extends Node
## a674 dev probe: `--a674-probe=<dir>` with --no-title --no-cutscenes --no-bots --no-capture
## (real time, never --fixed-fps). Stands Vesk on street spots, alleys, under roofs, on the Mast, on sky routes and at the
## very edge of piers and routes; at each spot the level of every looping sound at the camera for SECS, summed per group:
## wind, street (area beds, hum), crowd, all; the ambience's low-pass; what a674's reading says there; first with its hooks off, then on. Writes
## <dir>/spots<shard>.tsv, one row a spot, and <dir>/<spot>.wav (the real mix without music and voice; `--a674-novw` = none).
## `--a674-voice` instead plays the same lines at the windiest spots, hooks off and on: how far the voice stands over the
## ambience in the speech band (duck284's taps), median and worst tenth.
## `--a674-only=a,b`, `--a674-shard=i/n`, `--a674-list` = where the spots are, then quit.
const F := preload("res://scripts/level/flake265/flake265.gd")
const LogT := preload("res://scripts/level/mix233/mix233_log.gd")
const Lvl := preload("res://scripts/level/sound495/sound495_probe.gd")
const A := preload("res://scripts/level/a674/a674.gd")
const SETTLE := 4.0
const SECS := 14.0
const WIND := ["wind_loop", "amb_route_wind", "amb_mast", "s50_cable_wind", "mast_wind_gust", "mast_flag_loop", "mk_wind_canvas"]
const CROWD := ["panic_crowd_loop", "panic_crowd_near_loop", "crowd_walla_panic", "crowd_walla_cheer", "plaza_crowd", "terrace_market", "docks_fish_market"]
## island -> kind of its centre; EDGE = also the edge of its floor with the most open air
const CENTRE := {"plaza": "street", "terrace": "street", "junkyard": "street", "gardens": "street", "arena": "street",
	"mast_landing": "mast", "gallery": "mast", "dish_deck": "mast", "mast_pylon_top": "mast",
	"junk_viaduct": "sky", "plaza_viaduct": "sky", "yard_approach_span": "sky", "pier_gangway": "sky", "pier_a": "pier", "pier_c": "pier", "pier_d": "pier"}
const EDGE := ["junk_viaduct", "plaza_viaduct", "yard_approach_span", "pier_gangway", "pier_a", "pier_c", "pier_d", "gallery", "mast_landing", "plaza", "terrace"]
## closed-in places, from space386's survey
const CLOSED := [["plaza_alley", "alley", Vector3(-17, 0, 41)], ["terrace_alley", "alley", Vector3(-59, 0, 26)], ["pier_d_alley", "alley", Vector3(100, 0, 26)],
	["yard_row_alley", "alley", Vector3(-56, 0, -133)], ["plaza_roof", "roof", Vector3(-17, 0, 23)], ["junk_works_roof", "roof", Vector3(-35, 0, 89)],
	["pier_d_roof", "roof", Vector3(109, 0, 47)], ["depot_roof", "roof", Vector3(127, 0, 20)]]
var dir := ""

func _arg(k: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return ""

func _ready() -> void:
	process_priority = 20000
	dir = _arg("--a674-probe")
	_run.call_deferred()

func _spots() -> Array:
	var L = Game.level
	var out: Array = []
	for n in CENTRE:
		if not L.islands.has(n): print("[a674] no island ", n); continue
		out.append([n, CENTRE[n], Lvl._floor(L.islands[n], float(L.heights.get(n, 0.0)))])
	for n in EDGE:
		if not L.islands.has(n): continue
		var p := _edge(Lvl._floor(L.islands[n], float(L.heights.get(n, 0.0))))
		if p != Vector3.INF: out.append([n + "_edge", "edge", p])
	for c in CLOSED: out.append([c[0], c[1], _ground(c[2])])
	return out

func _ground(p: Vector3) -> Vector3:
	var h := (Game.level as Node3D).get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.8, 0), p - Vector3(0, 2.0, 0), 1))
	return h.position if not h.is_empty() else p

## the last bit of floor before a drop, over 16 directions from c: the one with the longest open run over the drop
func _edge(c: Vector3) -> Vector3:
	var ss := (Game.level as Node3D).get_world_3d().direct_space_state
	var best := Vector3.INF; var bo := 0
	for i in 16:
		var d := Vector3(cos(i * TAU / 16.0), 0, sin(i * TAU / 16.0))
		var p := c; var r := 0.5
		while r < 45.0:
			var q := c + d * r
			var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 2.0, 0), q + Vector3(0, -7.0, 0), 1))
			if h.is_empty(): break
			if absf(h.position.y - p.y) > 0.6: r = 99.0; break
			p = h.position; r += 0.5
		if r >= 45.0 or p.distance_to(c) < 0.6: continue
		p -= d * 0.7
		var side: Array[bool] = []; var drop: Array[bool] = []
		_ring(p + Vector3(0, 0.08, 0), side, drop)
		var o := drop.count(true) * 2 - side.count(true)
		if best == Vector3.INF or o > bo: bo = o; best = p
	return best

func _ring(at: Vector3, side: Array[bool], drop: Array[bool]) -> void:
	var t := Node3D.new(); Game.level.add_child(t); t.global_position = at
	var a := A.new(); a.side.resize(8); a.drop.resize(8)
	for i in 8: a._look(t, i)
	side.assign(a.side); drop.assign(a.drop)
	a.free(); t.free()

func _run() -> void:
	if not await F.wait(self, 16.0): return
	var pl: Node3D = Game.player
	var only := _arg("--a674-only").split(",", false)
	var sh := _arg("--a674-shard")
	var list := OS.get_cmdline_user_args().has("--a674-list")
	var vw := not OS.get_cmdline_user_args().has("--a674-novw")
	if OS.get_cmdline_user_args().has("--a674-voice"):
		await _voices(pl, only)
		get_tree().quit(); return
	var S := Lvl.new()          # sound495's level reader (not in the tree)
	S.H = LogT.new(); S.H.rms = JSON.parse_string(FileAccess.get_file_as_string("res://scripts/level/mix233/rms.json"))
	add_child(S.H); S.H.set_process(false)
	for b in ["Music", "Voice"]: AudioServer.set_bus_mute(AudioServer.get_bus_index(b), true)
	var rec := AudioEffectRecord.new(); AudioServer.add_bus_effect(0, rec)
	var rows: PackedStringArray = ["spot\tkind\tpass\ty\tdrops\twalls\tcover\tair\tclosed\twind\tstreet\tcrowd\tall\tlowpass\ttop"]
	var spots := _spots()
	for i in spots.size():
		var s: Array = spots[i]
		if not only.is_empty() and not only.has(s[0]): continue
		if sh != "" and i % int(sh.get_slice("/", 1)) != int(sh.get_slice("/", 0)): continue
		var side: Array[bool] = []; var drop: Array[bool] = []
		pl.process_mode = Node.PROCESS_MODE_DISABLED
		pl.global_position = (s[2] as Vector3) + Vector3(0, 0.08, 0)
		if Game.cam and Game.cam.has_method("snap"): Game.cam.snap(pl)
		if list:
			_ring(pl.global_position, side, drop)
			print("[a674] %-22s %-6s %s drops %d walls %d" % [s[0], s[1], (s[2] as Vector3).snapped(Vector3(0.1, 0.1, 0.1)), drop.count(true), side.count(true)])
			continue
		if not await F.wait(self, SETTLE): return
		_ring(pl.global_position, side, drop)
		var cover := float(Snd.director.cover)
		# the same place twice in a row, the pass's hooks off (0 dB) then on: one wind band (14 s) each
		var node: Node = A.inst
		for on in ([false, true] if node != null else [false]):
			A.inst = node if on else null
			if on and not await F.wait(self, 2.0): return
			if vw: rec.set_recording_active(true)
			var sum := {}
			var g := {"wind": 0.0, "street": 0.0, "crowd": 0.0, "all": 0.0}
			var n := 0
			var lp := 0.0
			var spent := 0
			while n < int(SECS):
				if not await F.wait(self, 1.0): return
				spent += 1
				if Snd.talking() and spent < 45: continue     # the mix dips the ambience under a voice line
				n += 1
				lp += Snd.bus_fx("Amb", "AudioEffectLowPassFilter").cutoff_hz
				for p in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false) + get_tree().root.find_children("*", "AudioStreamPlayer", true, false):
					if not p.playing or p.stream == null or not S._looped(p.stream) or p.bus == &"Music" or p.bus == &"Voice": continue
					var nm: String = S.H._name(p, p.stream)
					var pw := db_to_linear(_level(S.H, p, nm)) ** 2
					var k := _group(nm)
					g.all += pw
					if k != "": g[k] += pw
					sum[nm] = float(sum.get(nm, 0.0)) + pw
			rec.set_recording_active(false)
			var tag := "on" if on else "off"
			if vw and rec.get_recording(): rec.get_recording().save_to_wav("%s/%s_%s.wav" % [dir, s[0], tag])
			var top := sum.keys(); top.sort_custom(func(x, y): return sum[x] > sum[y])
			var tops: PackedStringArray = []
			for k in mini(6, top.size()): tops.append("%s %.0f" % [top[k], _db(sum[top[k]] / n)])
			rows.append("%s\t%s\t%s\t%.1f\t%d\t%d\t%.2f\t%.2f\t%.2f\t%.1f\t%.1f\t%.1f\t%.1f\t%.0f\t%s" % [s[0], s[1], tag, pl.global_position.y, drop.count(true), side.count(true), cover,
				node.air if node != null else 0.0, node.closed if node != null else 0.0, _db(g.wind / n), _db(g.street / n), _db(g.crowd / n), _db(g.all / n), lp / n, ", ".join(tops)])
			print("[a674] ", rows[-1])
		A.inst = node
	if not list:
		var fa := FileAccess.open("%s/spots%s.tsv" % [dir, sh.get_slice("/", 0)], FileAccess.WRITE)
		fa.store_string("\n".join(rows) + "\n"); fa.close()
	S.free()
	get_tree().quit()

const LINES := ["banter_antenna_farm_1", "banter_barge_1", "banter_cableway_1", "banter_bertha_2"]

func _voices(pl: Node3D, only: PackedStringArray) -> void:
	var D := preload("res://scripts/level/duck284/duck284.gd")
	D.ensure(); Snd._ensure_voice()
	var node: Node = A.inst
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Music"), true)
	for s in _spots():
		if not only.has(s[0]): continue
		pl.process_mode = Node.PROCESS_MODE_DISABLED
		pl.global_position = (s[2] as Vector3) + Vector3(0, 0.08, 0)
		if Game.cam and Game.cam.has_method("snap"): Game.cam.snap(pl)
		if not await F.wait(self, SETTLE): return
		for on in [false, true]:
			A.inst = node if on else null
			if not await F.wait(self, 2.0): return
			var mg: Array = []; var bed: Array = []
			for id in LINES:
				Snd._voice_now(id)
				var top := -200.0
				var rows: Array = []
				var t := 0.0
				while t < 5.0 and (t < 0.3 or Snd.talking()):
					if not await F.frame(self): return
					t += get_process_delta_time()
					var v := D.band("Voice"); var b := D.band("SFX")
					top = maxf(top, v); rows.append([v, b])
				for r in rows: if r[0] > -120.0 and r[0] >= top - 12.0: mg.append(r[0] - r[1]); bed.append(r[1])
			mg.sort(); bed.sort()
			if not mg.is_empty(): print("[a674] VOICE %s %s frames %d margin %.1f p10 %.1f bed %.1f" % [s[0], "on" if on else "off", mg.size(), mg[mg.size() / 2], mg[mg.size() / 10], bed[bed.size() / 2]])
	A.inst = node

func _level(H: Node, p: Node, nm: String) -> float:
	var db: float = p.volume_db + H._bus_db(p.bus) + float(H.rms.get(nm, [-22.0])[0])
	if p is AudioStreamPlayer3D:
		var d: float = maxf(get_viewport().get_camera_3d().global_position.distance_to(p.global_position), 0.1)
		var g: float = minf(p.unit_size / d, 1.0)
		if p.max_distance > 0.0: g *= maxf(0.0, 1.0 - d / p.max_distance)
		db += linear_to_db(maxf(g, 1e-6))
	return db

static func _db(pw: float) -> float:
	return 0.5 * linear_to_db(maxf(pw, 1e-12))

static func _group(nm: String) -> String:
	for w in WIND: if nm.begins_with(w): return "wind"
	for w in CROWD: if nm.begins_with(w): return "crowd"
	return "street" if nm.begins_with("amb_") or nm.begins_with("city_loop") else ""
