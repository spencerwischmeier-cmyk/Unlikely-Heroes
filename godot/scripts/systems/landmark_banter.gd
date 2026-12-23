extends Node
## Landmark banter: the first time Vesk passes one of the new landmarks, he and Dodger trade one short voiced
## exchange (audio/voice/banter_<spot>_<n>, subtitled from script.json "banter"; art/voice_banter.py).
##   docks: the three named cranes (OLD MAGGIE, BERTHA, GRUMPY GULL) and the sky-fish market
##   mast:  the KHRB station office and the antenna farm
##   routes: the Skyline Cableway station and the airship barge
##   secrets: each secret's chalk hint (a few seconds after Dodger's hint line)
## Once per save (Game.data.collected "banter:<spot>"), never in a fight, a cutscene, or over another line or
## subtitle; a story/voice line that starts mid-exchange ends the exchange there.
## `--no-landmark-banter` turns it off; `--banter-debug` prints what it does.
## intro37 (`--no-intro37` turns it off): two exchanges that used to sit in the opening cutscene now play in the game:
##   i37_dayoff   after Dodger is airborne, on the way out of the junkyard: his alphabetized scrap pile, Vesk's day off
##   i37_gizmart  the first time Vesk walks up to a Gizmart kiosk: "Clock in? Ha! I'm self-employed!" and the hard hats
## These two are only marked done once the whole exchange was heard (a line that cuts in lets them try again later).

# spot -> [centre (final coordinates), radius across, height window]
const SPOTS := {
	"old_maggie": [Vector3(83.0, 0.0, 41.0), 15.0, 9.0],
	"bertha": [Vector3(99.0, 4.0, -13.0), 15.0, 9.0],
	"grumpy_gull": [Vector3(88.0, 6.0, -49.5), 15.0, 9.0],
	"fish_market": [Vector3(69.6, 0.0, 41.6), 7.0, 5.0],
	"khrb": [Vector3(26.0, 8.0, -55.0), 9.0, 6.0],
	"antenna_farm": [Vector3(8.0, 7.5, -55.0), 9.0, 6.0],   # seen from the cableway terminal and the gallery's west end
	"cableway": [Vector3(-24.5, 6.6, -40.0), 8.0, 6.0],
	"barge": [Vector3(58.0, 3.1, -34.0), 9.0, 6.0],
}
const I37 := {"i37_dayoff": ["intro_05", "intro_06"], "i37_gizmart": ["cs_intro_gizmart", "cs_intro_gizmart_2"]}
const SECRET_DELAY := 4.0    # after Dodger's chalk-hint line (a subtitle) has had its moment

var on := true
var test := false
var said := {}
var debug := false
var lines := {}              # spot -> [line ids]
var cur: Array = []          # the exchange being spoken: remaining ids
var cur_spot := ""
var gap := 0.0               # a breath between the lines of an exchange
var tick := 0.0
var quiet_until := 0.0       # after another line or an exchange, wait a while
var secrets: Node            # w_secrets.gd's watcher (lines with .done)
var secret_at := {}          # key -> time its hint fired

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	debug = args.has("--banter-debug")
	on = not args.has("--no-landmark-banter")
	for a in args:
		if a.begins_with("--traverse") or a.begins_with("--enemy-test") or (a == "--story-auto" and not OS.get_cmdline_user_args().has("--teach-pace")): on = false
	# `--banter-test`: on even with test flags, and nothing read from / written to the save
	test = args.has("--banter-test")
	if test: on = true
	if not on: return
	for sp in SPOTS.keys() + ["secret_flue", "secret_sign", "secret_twin", "secret_pop"]:
		var ids := []
		for i in range(1, 6):
			if ResourceLoader.exists("res://audio/voice/banter_%s_%d.ogg" % [sp, i]): ids.append("banter_%s_%d" % [sp, i])
		if not ids.is_empty(): lines[sp] = ids
	if not args.has("--no-intro37"):
		for sp in I37:
			if (I37[sp] as Array).all(func(id): return ResourceLoader.exists(Snd.vpath(id))): lines[sp] = I37[sp]
	Snd.line_started.connect(_on_line)

func _now() -> float:
	return preload("res://scripts/level/f939/f939.gd").sec()

func _on_line(id: String, _sp: String, _t: String) -> void:
	if id.begins_with("banter_") or (cur_spot != "" and (lines.get(cur_spot, []) as Array).has(id)): return   # (our own lines)
	# someone else is talking: the exchange stops here, and nothing new starts for a while
	if not cur.is_empty():
		if debug: print("[banter] %s cut off by %s" % [cur_spot, id])
		if I37.has(cur_spot):   # heard only in part: try again later
			said.erase(cur_spot); Game.data.collected.erase("banter:" + cur_spot)
		cur.clear()
	var n := 3.0
	var path := Snd.vpath(id)
	if ResourceLoader.exists(path): n += (load(path) as AudioStream).get_length()
	quiet_until = maxf(quiet_until, _now() + n)

func _busy() -> bool:
	if Game.input_locked: return true
	if Snd.voice_player != null and Snd.voice_player.playing: return true
	if not Snd.voice_queue.is_empty(): return true
	if Game.hud and "sub_t" in Game.hud and float(Game.hud.sub_t) > 0.0: return true
	var d: Node = Snd.director if Snd.director != null and is_instance_valid(Snd.director) else null
	if d and d.get("combat") == true: return true
	if preload("res://scripts/level/story495/story495.gd").zone_close(): return true   # story495: the next area's own lines would cut the reply
	if preload("res://scripts/level/jobs496/jobs496.gd").hush(): return true     # jobs496: not over a side job
	return _now() < quiet_until

func _done(sp: String) -> bool:
	if test: return said.has(sp)
	return bool(Game.data.collected.get("banter:" + sp, false))

func _process(dt: float) -> void:
	if not on or Game.level == null or not is_instance_valid(Game.level) or Game.player == null or not is_instance_valid(Game.player): return
	# an exchange in progress: next line once the last one has finished
	if not cur.is_empty():
		if Snd.voice_player != null and Snd.voice_player.playing: gap = 0.3; return
		gap -= dt
		if gap > 0.0: return
		Snd.voice(cur.pop_front())
		gap = 0.3
		if cur.is_empty(): quiet_until = _now() + 12.0
		return
	tick -= dt
	if tick > 0.0: return
	tick = 0.25
	if secrets == null or not is_instance_valid(secrets): secrets = _find_secrets()
	var pp: Vector3 = Game.player.global_position
	var now := _now()
	if secrets:
		for l in secrets.get("lines"):
			if l.get("done", false) and not secret_at.has(l.key): secret_at[l.key] = now
	if _busy(): return
	for sp in lines:
		if _done(sp): continue
		var go := false
		if SPOTS.has(sp):
			var s: Array = SPOTS[sp]
			var c: Vector3 = s[0]
			go = Vector2(pp.x - c.x, pp.z - c.z).length() < float(s[1]) and absf(pp.y - c.y) < float(s[2])
		elif sp == "i37_dayoff":
			var st = Game.story
			go = st != null and st.current_id() == "plaza" and not st.active and Game.is_complete("dodger_launch")
		elif sp == "i37_gizmart":
			go = _near_kiosk(pp, 6.0)
		elif sp.begins_with("secret_"):
			var k: String = sp.substr(7)
			go = secret_at.has(k) and now - float(secret_at[k]) > SECRET_DELAY and now - float(secret_at[k]) < 40.0
		if go:
			_start(sp)
			return

func _start(sp: String) -> void:
	said[sp] = true
	if not test:
		Game.data.collected["banter:" + sp] = true
		if Game.has_method("save"): Game.save()
	cur = lines[sp].duplicate(); cur_spot = sp; gap = 0.0
	if debug: print("[banter] %s: %s" % [sp, cur])

func _near_kiosk(pp: Vector3, r: float) -> bool:
	var g: Node = Game.main.get_node_or_null("Gizmart") if Game.main else null
	if g == null or not ("kiosks" in g): return false
	for k in g.kiosks:
		var n = k.get("node")
		if is_instance_valid(n) and n is Node3D and (n as Node3D).global_position.distance_to(pp) < r: return true
	return false

func _find_secrets() -> Node:
	for c in Game.level.get_children():
		if c.get("lines") is Array and c.get("caches") is Array: return c
	return null
