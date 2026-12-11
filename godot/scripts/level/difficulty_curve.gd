extends RefCounted
## gentle38: the difficulty curve across a level, from a per-level data table (`--no-gentle38` turns it all off).
## Each level may have res://scripts/level/curves/<Game.data.level>.gd with a `const CURVE := {...}`:
##   scalar  (float) the level's overall enemy damage: every zone's dmg is multiplied by it. Level 1 is the
##           gentle start (below 1); later levels raise it (the difficulty setting still applies on top).
##   base    (row) used where no zone row applies (route skirmishes, travel between zones)
##   zones   zone id -> row. A zone's row applies while its fight runs (Game.story.active on that zone), and the
##           level's `kind = "boss"` zone row applies while a boss (group "boss") is up.
## A row (every key optional; missing = no change):
##   dmg     enemy damage multiplier (fractions carry over between hits, as the difficulty setting's do)
##   gap     multiplier on the spacing between enemy shots (combat.claim_aim's SHOT_GAP): above 1 = calmer
##   aimers  at most this many bots may wind up a shot at once (lower of this and the difficulty's)
##   cells   multiplier on the chance a bot drops a repair cell when it dies (enemy.gd, 15 %)
##   bump    multiplier on the pause between a Work Crew roller's body bumps on Vesk (1.2 s): above 1 = a player who
##           is pinned against the crew is hit less often (fix45)
##   trim    { wave index: { kind: n } } takes n of that kind out of that wave (never below 0; never the last of
##           a kind that is the zone's only one of it, so each zone keeps its enemies and character)
##   pace    extra seconds before each wave after the first drops in (story.gd wave_delay)
##   first   first_wave_delay override (seconds before the first wave)
## Flags, one per knob: --no-g38-dmg, --no-g38-aggro (gap + aimers), --no-g38-cells, --no-g38-waves (trim),
## --no-g38-pace (pace + first). `--g38-log` prints the applied rows and each scaled hit.
## A level without a curve file, or a zone without a row, plays exactly as before.

const DIR := "res://scripts/level/curves/"
const NEUTRAL := {}

static var _curve := {}
static var _level := ""
static var _frame := -1
static var _row: Dictionary = NEUTRAL
static var _boss_id := ""

static func args() -> PackedStringArray: return OS.get_cmdline_user_args()
static func on(part := "") -> bool:
	if args().has("--no-gentle38"): return false
	return part == "" or not args().has("--no-g38-" + part)

static func curve() -> Dictionary:
	var lv: String = String(Game.data.get("level", "")) if Game.data else ""
	if lv == _level: return _curve
	if Game.level == null: return {}      # not built yet: look again later
	_level = lv; _curve = {}
	var path := DIR + lv + ".gd"
	if lv != "" and ResourceLoader.exists(path):
		var sc: Script = load(path)
		var c = sc.get_script_constant_map().get("CURVE", {})
		if c is Dictionary: _curve = c
	_boss_id = ""
	if Game.level and "zones" in Game.level:
		for z in Game.level.zones: if z.get("kind", "") == "boss": _boss_id = z.id
	return _curve

## The row in force now (cached per physics frame).
static func row() -> Dictionary:
	if not on(): return NEUTRAL
	var f := Engine.get_physics_frames()
	if f == _frame: return _row
	_frame = f; _row = NEUTRAL
	var c := curve()
	if c.is_empty(): return _row
	var zs: Dictionary = c.get("zones", {})
	var st = Game.story
	var tree := Engine.get_main_loop() as SceneTree
	if _boss_id != "" and zs.has(_boss_id) and tree and tree.get_first_node_in_group("boss") != null:
		_row = zs[_boss_id]
	elif st and st.active and zs.has(st.current_id()):
		_row = zs[st.current_id()]
	else:
		_row = c.get("base", NEUTRAL)
	return _row

## Enemy damage multiplier now (level scalar x zone row).
static func dmg() -> float:
	if not on("dmg"): return 1.0
	var c := curve()
	if c.is_empty(): return 1.0
	var m := float(c.get("scalar", 1.0)) * float(row().get("dmg", 1.0))
	# hard249: while the boss row is in force, the boss's spec may push its fight's damage up (Crane Bot dmg_mult)
	if _boss_id != "" and _row == c.get("zones", {}).get(_boss_id):
		var tree := Engine.get_main_loop() as SceneTree
		var b = tree.get_first_node_in_group("boss") if tree else null
		if b and b.get("spec") != null and b.spec.get("dmg_mult") != null: m *= float(b.spec.dmg_mult)
	return m

static func gap() -> float:
	if not on("aggro"): return 1.0
	return float(row().get("gap", 1.0))

static func aimers(cap: int) -> int:
	if not on("aggro"): return cap
	return mini(cap, int(row().get("aimers", cap)))

static func bump() -> float:
	if not on("aggro"): return 1.0
	return float(row().get("bump", 1.0))

static func cells() -> float:
	if not on("cells"): return 1.0
	return float(row().get("cells", 1.0))

static func pace() -> float:
	if not on("pace"): return 0.0
	return float(row().get("pace", 0.0))

## At story start: trims waves and sets first-wave delays in the level's final zone list (after every area file
## rewrote it). Runs once per zone list.
static func apply_zones(zones: Array) -> void:
	if not on(): return
	var c := curve()
	if c.is_empty(): return
	var zs: Dictionary = c.get("zones", {})
	for z in zones:
		if not zs.has(z.id) or z.get("_g38", false): continue
		var r: Dictionary = zs[z.id]
		z["_g38"] = true
		if on("pace") and r.has("first"): z["first_wave_delay"] = float(r.first)
		if on("waves") and r.has("trim") and z.has("waves"):
			var w: Array = (z.waves as Array).map(func(x: Dictionary): return x.duplicate())
			var total := {}
			for wi in w: for k in wi: if wi[k] is int: total[k] = int(total.get(k, 0)) + int(wi[k])
			for i in r.trim:
				if int(i) >= w.size(): continue
				for k in r.trim[i]:
					var have := int(w[int(i)].get(k, 0))
					var take := mini(int(r.trim[i][k]), have)
					take = mini(take, int(total.get(k, 0)) - 1)   # the zone keeps at least one of each kind it had
					if take <= 0: continue
					w[int(i)][k] = have - take; total[k] = int(total[k]) - take
					if w[int(i)][k] == 0: w[int(i)].erase(k)
			z.waves = w.filter(func(x: Dictionary): return x.keys().any(func(k): return x[k] is int and x[k] > 0 and k != "at"))
		if args().has("--g38-log"): print("[g38] %s row %s -> waves %s" % [z.id, r, z.get("waves", [])])

## `--g38-dump`: the final zone list's fights (for the curve table).
static func dump(zones: Array) -> void:
	for z in zones:
		var parts := []
		for key in ["waves", "guards", "squads"]:
			if z.has(key): parts.append("%s=%s" % [key, (z[key] as Array).map(func(x): return _kinds(x))])
		print("[g38-dump] %s kind=%s %s" % [z.id, z.get("kind", "fight"), " ".join(parts)])

static func _kinds(x) -> Dictionary:
	var o := {}
	if x is Dictionary:
		for k in x: if x[k] is int and k in ["roller", "plated", "hornet", "welder", "crew", "chief", "patch", "hoarder"]: o[k] = x[k]
	return o
