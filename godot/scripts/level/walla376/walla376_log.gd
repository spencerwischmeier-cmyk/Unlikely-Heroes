extends Node
## walla376 logger: `--walla376-log=<file>` (with story-auto, play, or the walk driver walla376_walk.gd).
## Every 0.25 s it lists the crowd voices that are playing against the citizens that are really there:
##   TICK t mood(panic/lib/calm) people near20 near40 onscreen crowd_db                 (crowd_db = energy sum of the crowd voices at
##        the listener, from each player's volume and inverse-distance roll-off; mood = panic / calm (crowd.calm))
##   SRC  t file cls fmood d est near12 nearest lib12 town12                         (one per audible crowd voice: cls bed / walla /
##        bark / react / cheer / lib / sfx; fmood panic / calm / any; est dB at the listener; near12 = people within
##        12 m of the source; nearest = metres to the closest person)
##   START t file cls near_at_start est_db                                     (a crowd one-shot begins)
##   EVT  t kind x z                                                    (bot_killed, zone_cleared, boss_defeated, stamp)
## tools/walla376_sum.py turns it into the findings and the test.
const PANIC_BEDS := ["panic_crowd_loop", "panic_crowd_near_loop", "crowd_walla_panic"]
const CALM_BEDS := ["crowd_walla_cheer", "plaza_crowd", "terrace_market", "docks_fish_market", "s114_murmur"]
const CHEERS := ["s114_cheer_far", "yard_cheer"]
const SP := ["bird", "frog", "mole", "goat"]

var f: FileAccess
var t := 0.0
var tick := 0.0
var scan := 0.0
var players: Array = []
var was := {}             # player -> stream it was playing
var crowd: Node = null
var last_stamp := 0.0
var libs: Array = []
var towns: Array = []         # the townsfolk among people / libs (they stand calm through a panic)
var yard: Node = null

static func wanted() -> bool:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--walla376-log") or a.begins_with("--walla376-walk"): return true
	return false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 500     # reads levels after everyone (walla376 is 400) has written them
	var path := "user://walla376.log"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--walla376-log="): path = a.substr(15)
	f = FileAccess.open(path, FileAccess.WRITE)
	_w("HDR walla376 %s" % ("OFF" if OS.get_cmdline_user_args().has("--no-walla376") else "ON"))
	Game.bot_killed.connect(func(_b, pos: Vector3, _k): _w("EVT %.2f bot_killed %.1f %.1f" % [t, pos.x, pos.z]))
	Game.zone_cleared.connect(func(id): _w("EVT %.2f zone_cleared %s 0" % [t, id]))
	Game.boss_defeated.connect(func(n): _w("EVT %.2f boss_defeated 0 0" % t))

## duplicated streams (loop copies) lose their resource_path: name them by their shared packet data
static var _ids := {}
## spike498: name_of's table made one sound a frame (all in one frame took 28 ms, at the first level search); true once it
## is there. name_of makes it whole if it is asked first, as before.
static var _ids_new := {}
static var _ids_at := 0
static func ids_ready() -> bool:
	if not _ids.is_empty(): return true
	var names: Array = PANIC_BEDS + CALM_BEDS + CHEERS
	if _ids_at < names.size():
		_id_of(names[_ids_at], _ids_new); _ids_at += 1
		return false
	_ids = _ids_new; _ids_new = {}; _ids_at = 0
	return true

static func _id_of(n: String, ids: Dictionary) -> void:
	if not Snd.has_sound(n): return
	var o: AudioStream = Snd.stream(n)
	if o is AudioStreamOggVorbis: ids[(o as AudioStreamOggVorbis).packet_sequence] = n
	elif o is AudioStreamMP3: ids[_mp3_key(o)] = n

static func name_of(s: AudioStream) -> String:
	if s == null: return ""
	if s.resource_path != "": return s.resource_path.get_file().get_basename()
	if _ids.is_empty():
		for n in PANIC_BEDS + CALM_BEDS + CHEERS: _id_of(n, _ids)
	if s is AudioStreamOggVorbis: return String(_ids.get((s as AudioStreamOggVorbis).packet_sequence, ""))
	if s is AudioStreamMP3:
		var id := s.get_instance_id()
		if not _mp3s.has(id): _mp3s[id] = String(_ids.get(_mp3_key(s), ""))
		return _mp3s[id]
	return ""

## constant-bitrate MP3s of the same length have the same byte count (yard_cheer = docks_forklift_beep = 4 more), so
## a copied MP3 is known by its size plus a hash of 2 KB from its middle (worked out once per stream)
static var _mp3s := {}
static func _mp3_key(s: AudioStreamMP3) -> String:
	var d := s.data
	var m := d.size() / 2
	return "%d:%d" % [d.size(), hash(d.slice(m, mini(d.size(), m + 2048)))]

func _w(s: String) -> void:
	if f: f.store_line(s); f.flush()

## file name -> [class, mood] or [] when it is not a crowd voice
static func classify(n: String) -> Array:
	if n in PANIC_BEDS: return ["walla" if n.begins_with("crowd_") else "bed", "panic"]
	if n in CALM_BEDS: return ["walla" if n.begins_with("crowd_") else "bed", "calm"]
	if n in CHEERS: return ["cheer", "calm"]
	var p := n.split("_")
	if p.size() >= 3 and p[0] == "panic" and p[1] in SP:
		if p[2] == "gasp" or p[2] == "whoa": return ["react", "any"]
		if p[2] == "cheer": return ["cheer", "any"]
		return ["bark", "panic"]
	if p.size() >= 3 and p[0] == "lib" and p[1] in SP: return ["lib", "calm"]
	return []

func _people() -> Array:
	if crowd == null or not is_instance_valid(crowd):
		crowd = Game.level.find_child("Crowd", true, false) if Game.level and is_instance_valid(Game.level) else null
	var out := []
	libs.clear()
	# the yard's crane-fight fans are people too (yard_life.gd, not the crowd)
	if yard == null and Game.level: yard = Game.level.find_child("YardLife", true, false)
	if yard and is_instance_valid(yard) and yard.get("fans") != null:
		for fa in yard.fans: if is_instance_valid(fa.node) and fa.node.is_visible_in_tree(): out.append((fa.node as Node3D).global_position)
	# townsfolk of the life48 family (vendors, chatters, people who step out once a zone is done): calm people
	towns.clear()
	for q in town_people():
		out.append(q); libs.append(q); towns.append(q)
	if crowd == null: return out
	for p in crowd.people:
		if p.get("active", true) and p.state != "gone" and p.node and p.node.visible:
			out.append(p.pos)
			if p.get("lib", false): libs.append(p.pos)
	return out

## positions of the visible life48-family townsfolk (Life48 / Life70 / Life102 under the level; snd114 talks over these)
static var _lives: Array = []
static var _lives_of: Node = null
static func town_people() -> Array:
	var out := []
	var lv: Node = Game.level if Game.level and is_instance_valid(Game.level) else null
	if lv == null: return out
	if _lives_of != lv:
		_lives_of = lv; _lives.clear()
		for c in lv.get_children():
			if c.name in ["Life48", "Life70", "Life102"] and "items" in c: _lives.append(c)
	for l in _lives:
		if not is_instance_valid(l) or not l.visible: continue
		for it in l.items:
			if it.k == "person" and is_instance_valid(it.n) and (it.n as Node3D).visible: out.append(it.pos)
	return out

static func est_db(p: Node, at: Vector3) -> float:
	if p is AudioStreamPlayer3D:
		var q := p as AudioStreamPlayer3D
		var d := q.global_position.distance_to(at)
		if q.max_distance > 0.0 and d > q.max_distance: return -99.0
		return q.volume_db - 20.0 * log(maxf(d, q.unit_size) / q.unit_size) / log(10.0)
	return (p as AudioStreamPlayer).volume_db

func _process(dt: float) -> void:
	t += dt
	scan -= dt
	if scan <= 0.0:
		scan = 2.0
		players = get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false) + get_tree().root.find_children("*", "AudioStreamPlayer", true, false)
	var fr: Node = Game.main.get_node_or_null("FightReward") if Game.main else null
	if fr != null and fr.get("stamp_t") != null:
		if float(fr.stamp_t) > last_stamp + 0.5: _w("EVT %.2f stamp 0 0" % t)
		last_stamp = float(fr.stamp_t)
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var at := cam.global_position
	var ppl := _people()
	# one-shot starts (every frame, so short barks are not missed)
	for p in players:
		if not is_instance_valid(p): continue
		var s: AudioStream = p.stream
		var on: bool = p.playing and s != null
		if on and was.get(p) != s:
			var n := name_of(s)
			var c := classify(n)
			if n == "crowd_walla_cheer" and p is AudioStreamPlayer3D and Snd.pool3.has(p): c = ["cheer", "calm"]   # event78's hop-and-wave one-shot
			if not c.is_empty() and c[0] in ["bark", "react", "cheer", "lib"] and p is AudioStreamPlayer3D:
				_w("START %.2f %s %s %.1f %.1f" % [t, n, c[0], _nearest(ppl, (p as AudioStreamPlayer3D).global_position), est_db(p, cam.global_position) if cam else 0.0])
		was[p] = s if on else null
	tick -= dt
	if tick > 0.0: return
	tick = 0.25
	var near20 := 0; var near40 := 0; var ons := 0
	for q in ppl:
		var d: float = (q as Vector3).distance_to(at)
		if d < 20.0: near20 += 1
		if d < 40.0: near40 += 1
		if d < 60.0 and cam.is_position_in_frustum(q): ons += 1
	var e := 0.0
	var rows := []
	for p in players:
		if not is_instance_valid(p) or not p.playing or p.stream == null: continue
		var n: String = name_of(p.stream)
		var c := classify(n)
		if n == "crowd_walla_cheer" and p is AudioStreamPlayer3D and Snd.pool3.has(p): c = ["cheer", "calm"]   # event78's hop-and-wave one-shot
		if c.is_empty(): continue
		var db := est_db(p, at)
		if db < -60.0: continue
		e += db_to_linear(db) ** 2
		var src: Vector3 = (p as AudioStreamPlayer3D).global_position if p is AudioStreamPlayer3D else at
		var n12 := 0
		for q in ppl: if (q as Vector3).distance_to(src) < 12.0: n12 += 1
		var l12 := 0
		for q in libs: if (q as Vector3).distance_to(src) < 12.0: l12 += 1
		var t12 := 0
		for q in towns: if (q as Vector3).distance_to(src) < 12.0: t12 += 1
		rows.append("SRC %.2f %s %s %s %.1f %.1f %d %.1f %d %d" % [t, n, c[0], c[1], src.distance_to(at), db, n12, _nearest(ppl, src), l12, t12])
	var nl := 0
	for q in libs: if (q as Vector3).distance_to(at) < 20.0: nl += 1
	# calm = the Crane Bot is down; lib = most people near Vesk have been freed (their area is liberated); else panic
	var mood := "calm" if crowd != null and is_instance_valid(crowd) and crowd.get("calm") == true else ("lib" if near20 > 0 and nl * 2 >= near20 else "panic")
	_w("TICK %.2f %s %d %d %d %d %.1f" % [t, mood, ppl.size(), near20, near40, ons, linear_to_db(sqrt(e)) if e > 0.0 else -99.0])
	for r in rows: _w(r)

func _nearest(ppl: Array, at: Vector3) -> float:
	var b := 999.0
	for q in ppl: b = minf(b, (q as Vector3).distance_to(at))
	return b
