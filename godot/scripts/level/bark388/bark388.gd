extends RefCounted
## bark388: every bark fits the moment it's said in (`--no-bark388` = off). The logger (bark388_log.gd) shares the
## line kinds and the moment (context) with the fix, so what it flags is what the gate below drops.

static var ON := not OS.get_cmdline_user_args().has("--no-bark388")
static var stats := {}          # reason -> lines dropped
const T302 := preload("res://scripts/level/truth302/truth302.gd")
const V176 := preload("res://scripts/level/voice176/voice176.gd")

# ---------------------------------------------------------------- the fix
## Found with the logger over story-auto, 10 min of free roam and 8 bot zone fights (normal and weak bot). Each gate
## drops a line at the moment it would start (cancel-if-stale), so a line that waited in a queue is checked as it plays:
##   Snd._voice_now   drop(): a reply whose first line was never heard (not the story's own zone lines, which stand
##                    alone), praise with nothing to praise (Vesk knocked out, or nothing hit for 5 s), "Plated one!
##                    Bolts bounce off" after the player already cracked one, Gizmart / Mabbet / courier small talk
##                    while a fight is on
##   lines61          l61_ok(): "Done. Anybody else? Didn't think so." only when the story's fight is really over (not
##                    in the gap between waves), a streak line not after a knockout, "Here they come" only with bots near,
##                    arrival / idle / find / vendor chat not while a fight is on
##   yard_life        pa_ok(): Grudd's loudspeaker jokes wait out a fight
##   crowd / liberation  world_ok(): a citizen asking the way to the area he is in ("Are the docks this way?" in the
##                    docks), thanks and cheers while a fight is on, panic shouts in a freed area or a calm city

static var heard := {}          # line id -> time it started
static var ev := {}             # kill / hit / ko -> time
static var _hooked := false
static func now() -> float: return preload("res://scripts/level/f939/f939.gd").sec()

static func _hook() -> void:
	if _hooked: return
	_hooked = true
	Snd.line_started.connect(func(id, _sp, _tx): heard[id] = now())
	Game.bot_killed.connect(func(_b, _p, _k): ev.kill = now())
	Game.bot_hit.connect(func(_b, _a): ev.hit = now())
	Game.player_downed.connect(func(): ev.ko = now())

static func _ago(k: String) -> float: return now() - float(ev.get(k, -999.0))

static func _drop(why: String) -> bool:
	stats[why] = int(stats.get(why, 0)) + 1
	return true

## Snd._voice_now: true = this cast line no longer fits the moment, skip it
static func drop(id: String) -> bool:
	if not ON: return false
	_hook()
	if Game.input_locked or Game.player == null or not is_instance_valid(Game.player): return false   # cutscenes keep every line
	if (Engine.get_main_loop() as SceneTree).paused: return false      # the settings menu's voice preview
	if is_praise(id) and (_ago("ko") < 6.0 or (_ago("hit") > 5.0 and _ago("kill") > 5.0)): return _drop("praise")
	if id.begins_with("dodger_platedFirst_") and heard.has("dodger_crackFirst_1"): return _drop("plated_late")
	if _has(id, FIGHT_QUIET) and V176.fight_on(): return _drop("chat_fight")
	T302._build_map()
	if not T302._map.has(id) and orphan(id, speaker(id), heard, now(), 40.0): return _drop("orphan")
	return false
const FIGHT_QUIET := ["gizmart_hello_", "gizmart_bye_", "gizmart_restock_", "mabbet_nag_", "mabbet_bye_", "courier_hello_"]

## lines61._can_start: may this exchange start now (no: it waits, and goes stale at its ttl like any other)
static func l61_ok(key: String) -> bool:
	if not ON: return true
	_hook()
	if key.begins_with("fight_end") and (fight_running() or int(bots_near(34.0)[0]) > 0): return false
	if key.begins_with("streak") and _ago("ko") < 6.0: return false
	if key.begins_with("fight_start") and int(bots_near(30.0)[0]) == 0: return false
	if key.begins_with("arrive") or key.begins_with("idle") or key.begins_with("collect") or key.begins_with("vendor"):
		if V176.fight_on(): return false      # (lines61's own calm test looks 34 m out; a fight counts bots 45 m out)
	return true

## the story's fight in this zone is still going (waves still to come)
static func fight_running() -> bool:
	var s = Game.story
	return s != null and is_instance_valid(s) and bool(s.get("active")) and preload("res://scripts/level/docks105/fight_clear.gd").fighting()

## yard_life: Grudd's ambient loudspeaker jokes
static func pa_ok() -> bool:
	return not ON or not V176.fight_on()

## crowd._say / liberation._say: a citizen's own line
static func world_ok(id: String) -> bool:
	if not preload("res://scripts/level/dodgerctx405/dodgerctx405.gd").world_ok(id): return false   # dodgerctx405: not over Dodger
	if not id.begins_with("panic_pa_") and not preload("res://scripts/level/voice498/voice498.gd").citizen_ok(): return false   # voice498: not over the free roam PA or another citizen
	if not ON: return true
	if (id.begins_with("lib_") or id.contains("_cheer_")) and V176.fight_on(): return not _drop("cheer_fight")
	var a := area()
	if is_panic(id) and not id.begins_with("panic_pa_") and (calm() or (a != "" and _lib() != null and _lib().is_liberated(a))): return not _drop("panic_freed")
	if a != "" and id.begins_with("panic_") and AREA_ASK.has(id) and AREA_ASK[id] == a: return not _drop("ask_here")
	return true
const AREA_ASK := {"panic_mole_4": "docks"}     # "Are the docks this way?"

# ---------------------------------------------------------------- what a line is
const PRAISE := ["dodger_combo_", "dodger_comboEnd_", "dodger_multi_", "dodger_air_", "dodger_far_", "dodger_rate_",
	"vesk_kill_", "l61_streak_"]
const WARN := ["dodger_spawn_", "us_", "l61_fight_start_"]
const NOT_BOTS := ["sp_"]      # setpiece warnings are about the setpiece (a rolling drum), not bots
const WARN_WORDS := ["watch out", "look out", "heads up", "behind you"]      # ("incoming" foretells a wave the story is about to send)
const CHAT := ["banter_", "l61_idle_", "l61_arrive_", "l61_collect_", "l61_vendor_", "pz_", "yp_", "tp_", "skp_", "plaza_ad_",
	"gizmart_hello_", "gizmart_bye_", "gizmart_restock_", "mabbet_nag_", "mabbet_bye_", "s30_", "courier_hello_", "gl_", "lib_"]
const AREA_WORDS := {"plaza": "plaza", "terrace": "terrace", "market": "terrace", "bazaar": "terrace", "gardens": "gardens",
	"garden": "gardens", "docks": "docks", "pier": "docks", "mast": "mast", "junkyard": "junkyard", "yard": "yard"}

static func _has(id: String, pre: Array) -> bool:
	for p in pre:
		if id.begins_with(p): return true
	return false

static func is_praise(id: String) -> bool: return _has(id, PRAISE)
static func is_chat(id: String) -> bool: return _has(id, CHAT) and not _has(id, NOT_CHAT)
const NOT_CHAT := ["yp_row_", "s30_chat_", "s30_haul_", "s30_out_"]     # fight call-outs and the overheard-crew beats
static func is_panic(id: String) -> bool:
	return id.begins_with("panic_") and not (id.contains("_cheer_") or id.contains("_whoa_") or id.contains("_gasp_"))
static func is_warn(id: String, text: String) -> bool:
	if _has(id, NOT_BOTS): return false
	if _has(id, WARN): return true
	var lo := text.to_lower()
	for w in WARN_WORDS:
		if lo.contains(w): return true
	return false

static func speaker(id: String) -> String:
	Snd._load_script()
	if Snd.script_lines.has(id): return str(Snd.script_lines[id][0])
	if id.begins_with("panic_") or id.begins_with("plaza_ad"): return id.get_slice("_", 0) + ":" + id.get_slice("_", 1)
	return id.get_slice("_", 0)

static var _panic_txt := {}
static func text(id: String) -> String:
	var s: String = Snd.subtitle(id)
	if s != "": return s
	if id.begins_with("panic_"):
		if _panic_txt.is_empty():
			var d = JSON.parse_string(FileAccess.get_file_as_string("res://audio/voice/panic_lines.json")) if FileAccess.file_exists("res://audio/voice/panic_lines.json") else null
			if d is Dictionary: _panic_txt = d
		return str(_panic_txt.get(id, ""))
	return ""

# ---------------------------------------------------------------- the moment
static func _lib() -> Node:
	return Game.main.get_node_or_null("Liberation") if Game.main else null

static func area() -> String:
	var lb := _lib()
	if lb == null or Game.player == null or not is_instance_valid(Game.player) or not lb.has_method("area_at"): return ""
	return lb.area_at(Game.player.global_position)

static func calm() -> bool:
	var pn = Game.level.get_node_or_null("Panic") if Game.level else null
	return pn != null and bool(pn.get("calm"))

## live bots near Vesk: [count within r, nearest distance]
static func bots_near(r: float) -> Array:
	var n := 0; var best := 999.0
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or Game.player == null or not is_instance_valid(Game.player): return [0, best]
	var pp: Vector3 = Game.player.global_position
	for b in tree.get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead") == true or not (b is Node3D) or not b.is_inside_tree(): continue
		var d := (b as Node3D).global_position.distance_to(pp)
		best = minf(best, d)
		if d < r: n += 1
	return [n, best]

static func boss_on() -> bool:
	var s = Game.story
	if s == null or not is_instance_valid(s) or not bool(s.get("active")): return false
	var i: int = s.get("index"); var zs: Array = s.get("zones")
	return i >= 0 and i < zs.size() and str((zs[i] as Dictionary).get("kind", "")) == "boss"

static func context() -> Dictionary:
	var a := area()
	var lb := _lib()
	var bn := bots_near(30.0)
	var s = Game.story
	var zone := "-"
	if s and is_instance_valid(s):
		var i: int = s.get("index"); var zs: Array = s.get("zones")
		zone = "%d:%s%s" % [i, str((zs[i] as Dictionary).get("id", "")) if i >= 0 and i < zs.size() else "", "*" if bool(s.get("active")) else ""]
	return {area = a, zone = zone, fight = V176.fight_on(), bots = int(bn[0]), near_bot = float(bn[1]),
		freed = a != "" and lb != null and lb.has_method("is_liberated") and lb.is_liberated(a), calm = calm(), boss = boss_on()}

# ---------------------------------------------------------------- does it fit
static func _since(ctx: Dictionary, k: String) -> float:
	return float(ctx.t) - float((ctx.ev as Dictionary).get(k, -999.0))

## the flags for a line said now (ctx: context() plus t, ev {event: t}, recent {line id: t heard})
static func classify(id: String, sp: String, text: String, ctx: Dictionary) -> Array:
	var f := []
	if is_praise(id) and (_since(ctx, "ko") < 6.0 or (_since(ctx, "miss") < 2.0 and _since(ctx, "kill") > 5.0 and _since(ctx, "hit") > 3.0)):
		f.append("PRAISE_MISS")
	if is_warn(id, text) and not ctx.boss and float(ctx.near_bot) > 35.0: f.append("WARN_EMPTY")
	var na := named_area(text)
	if na != "" and ctx.area != "" and not same_area(na, ctx.area): f.append("AREA")
	if is_panic(id) and (ctx.calm or (ctx.freed and not id.begins_with("panic_pa_"))): f.append("PANIC_FREED")      # (the PA is city-wide till the city calms)
	if (is_chat(id) or id.begins_with("yard_pa_") or id.contains("_cheer_")) and ctx.fight: f.append("CALM_FIGHT")
	if id.begins_with("l61_fight_end_") and (fight_running() or int(ctx.bots) > 0): f.append("END_EARLY")
	if id.begins_with("dodger_platedFirst_") and (ctx.recent as Dictionary).has("dodger_crackFirst_1"): f.append("ORDER")
	if AREA_ASK.has(id) and AREA_ASK[id] == ctx.area: f.append("AREA")
	if early(id): f.append("EARLY")
	if orphan(id, sp, ctx.recent, float(ctx.t), 40.0):
		T302._build_map()
		f.append("ORPHAN_ZONE" if T302._map.has(id) else "ORPHAN")
	return f

## the area a line says Vesk is in right now ("" when it names none): "<area>'s clear", "this <area>", "welcome to the
## <area>", "here in the <area>" ... A line that names a place to go, or a thing from there, says nothing about where he is.
static var _re_here: RegEx
static func named_area(text: String) -> String:
	if _re_here == null:
		var w := "(plaza|terrace|market|bazaar|gardens|garden|docks|pier|mast|junkyard|yard)"
		_re_here = RegEx.create_from_string("(?:\\b%s(?:'s| is) (?:clear|safe|quiet|done|free)|\\bthis %s\\b|welcome to (?:the )?%s\\b|(?:here|we're|you're) (?:in|on|at) (?:the )?%s\\b)" % [w, w, w, w])
	var m := _re_here.search(text.to_lower())
	if m == null: return ""
	for g in range(1, 5):
		if m.get_string(g) != "": return AREA_WORDS.get(m.get_string(g), "")
	return ""

## "yard" is also what the junkyard's own lines call it
static func same_area(said: String, here: String) -> bool:
	return said == here or (said == "yard" and here == "junkyard")

## a zone's line before the story got there
static func early(id: String) -> bool:
	var s = Game.story
	if s == null or not is_instance_valid(s): return false
	T302._build_map()
	if not T302._map.has(id): return false
	var zi: int = T302._map[id][0]
	var zs: Array = s.get("zones")
	var idx: int = s.get("index")
	if zi < 0 or zi >= zs.size(): return false
	if T302._map[id][1] == "enter": return idx < zi
	return idx < zi or (idx == zi and not Game.is_complete(str((zs[zi] as Dictionary).get("id", ""))) and bool(s.get("active")))

## a reply (line k of an exchange, from another speaker than line k-1) whose line k-1 was not heard just before
static func orphan(id: String, sp: String, recent: Dictionary, t: float, win := 25.0) -> bool:
	var i := id.rfind("_")
	if i < 0 or not id.substr(i + 1).is_valid_int(): return false
	var k := int(id.substr(i + 1))
	if k <= 1: return false
	var prev := "%s_%d" % [id.substr(0, i), k - 1]
	Snd._load_script()
	if not Snd.script_lines.has(prev) or str(Snd.script_lines[prev][0]) == sp: return false
	return t - float(recent.get(prev, -999.0)) > win
