extends Node
## save495 (2026-12-21): gaps left in what a quit keeps, found by quitting in every story zone (save495_test.gd,
## `--save495-test`). `--no-save495` puts all of it back as it was.
##  - PAID   Clearing a zone saves in the same tick, while save207 still counted the fight as running: the file left out
##           everything the fight had paid. The next save put it right, but closing the game before one lost it for good
##           (the zone is saved as done and never pays again).
##  - ONCE   save207 leaves a running fight's pay out of the save, because it is fought again. It also left out the pay of
##           one-time finds made during the fight (a secret cache, a mast sprocket, a busker's hat, a snoop cam ...). Those
##           are saved as found, so they never paid again. They are counted in now.
##  - AIR    Sprockets still flying when a fight starts (from the fight before, a side job) count as the player's, not as
##           the new fight's pay.
##  - OUTRO  The outro starts 4 s after the Crane Bot falls. A quit in those 4 s lost it for good; the save now remembers
##           it from the moment he is down (save207's s207_cut plays it on Continue).
##  - LAID   The sprockets laid out along the docks, the terrace and the gardens all came back on every Continue, so each quit
##           paid them again (the mast's have always been remembered). The save now remembers which are taken (data.laid).
##  - CLOSE  Closing the window (or, on phones, the tab / app going to the background) saved nothing: everything earned
##           since the last checkpoint was lost. The pause menu's own QUIT GAME has always saved; closing now does too.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-save495")
## one-time finds that pay sprockets: the key in Game.data.collected -> how many are dropped (10 each)
const PAYS := {
	"junk:lucky_clank": 14, "junk:crash_board": 6, "plaza:busker": 12, "plaza:lookout": 10, "docks:scale": 6, "docks:cards": 9,
	"terrace:steamer": 8, "terrace:pepper": 12, "gardens:topiary": 10, "gardens:koi": 8, "mast:radio": 7,
	"pylon:phone": 8, "pylon:perch": 10, "yard:clock": 10, "yard:unit42": 12, "yard:suggest": 10,
	"event78:fruit": 2, "event78:valve": 1, "event78:bell": 1, "event78:lamps": 2, "event78:kite": 2, "event78:lift": 2, "event78:pinwheel": 1,
}
const F888 := preload("res://scripts/level/f888/f888.gd")     # f888: pay that is spent already
const CACHE := 14
const MAST := 1
const CAM := 2
const LAID := { "DocksAnim": 0, "TerraceLife": 5, "GardenLife": 10 }     # owner -> what one pays (0: its own "value")

static var _paid0 := 0      # one-time pay already in the save when the fight started
static var _air0 := 0       # sprockets in the air when it started
static var _loaded := false # a game is being played (New Game or Continue pressed), not the title
static var _laid: Array = []      # this level's laid sprockets not picked up yet: [key, its node, its entry, its owner]
static var _laid_value := {}      # key -> what it pays

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_paid0 = 0; _air0 = 0; _loaded = false
	_laid = []; _laid_value = {}
	if ON: _list_laid(get_parent()); Game.boss_defeated.connect(_boss_down)

# ---------------------------------------------------------------- the wallet that goes in the file (save207.payload)
static func air() -> int:
	var n := 0
	if Game.combat and "pickups" in Game.combat:
		for p in Game.combat.pickups: if p.get("kind", "") == "nut": n += 10
	return n

## what the save's one-time finds have paid in all
static func once_total(d: Dictionary) -> int:
	var n := 0
	var col = d.get("collected")
	if col is Dictionary:
		for k: String in col:
			if not col[k]: continue
			var rest := k.substr(k.find(":") + 1)     # ("skyharbor:cache:sec_x"; the area finds have no level in front)
			if PAYS.has(k): n += PAYS[k]
			elif PAYS.has(rest): n += PAYS[rest]
			elif rest.begins_with("cache:"): n += CACHE
			elif rest.begins_with("mast_sprocket:"): n += MAST
			elif rest.begins_with("tip:"): n += int((preload("res://scripts/systems/liberation.gd").AREAS.get(rest.substr(4), {}) as Dictionary).get("tip", 0))
	var sj = d.get("side_jobs")
	if sj is Dictionary:
		for id in sj:
			if id == "cams_hit":
				if sj[id] is Array: n += CAM * (sj[id] as Array).size()
			elif sj[id] is Dictionary and sj[id].get("done", false): n += int(preload("res://scripts/systems/side_jobs.gd").job(id).get("nuts", 0))
	n *= 10
	if d.get("laid") is Array:
		for k in d.laid: n += int(_laid_value.get(k, 0))
	return n

static func fight_began() -> void:
	note_laid()
	_paid0 = once_total(Game.data); _air0 = air()

## the wallet as it should be read back after a quit now. `earned`: gained since the running fight began.
static func wallet(n: int, earned: int, fight: bool) -> int:
	var st: Node = Game.story
	var live: bool = fight and st != null and st.active and st.index >= 0 and st.index < st.zones.size() and not Game.is_complete(st.zones[st.index].id)
	note_laid()
	if not live: F888.no_fight(); return n + air()
	return F888.wallet(n - earned + _air0 + maxi(0, once_total(Game.data) - _paid0))

# ---------------------------------------------------------------- laid sprockets
## the level is built: list what is laid out, by where it was built (sway301 / place310 nudge a few later on)
static func _list_laid(L: Node) -> void:
	const G400 := preload("res://scripts/level/grab400/grab400.gd")
	_laid = []; _laid_value = {}
	for nm: String in LAID:
		var o: Node = L.find_child(nm, true, false)
		if o == null: continue
		for s: Dictionary in G400.items(o):
			var n := G400.node_of(s)
			if n == null: continue
			var p: Vector3 = s.pos
			var k := "%s:%d,%d,%d" % [nm, roundi(p.x * 10.0), roundi(p.y * 10.0), roundi(p.z * 10.0)]
			var v := int(s.get("value", 10)) if LAID[nm] == 0 else int(LAID[nm])
			_laid_value[k] = v; _laid.append([k, n, s, o])

## Continue: take away what the save says was picked up
static func _clear_laid() -> void:
	var have = Game.data.get("laid")
	if have == null: return
	if not (have is Array): Game.data.erase("laid"); return
	var gone := {}
	for k in have: gone[str(k)] = true
	for i in range(_laid.size() - 1, -1, -1):
		var e: Array = _laid[i]
		if not gone.has(e[0]): continue
		(e[3].get("sprockets") as Array).erase(e[2])
		if is_instance_valid(e[1]): e[1].queue_free()
		_laid.remove_at(i)

## the ones picked up since: into the data (called when the save is written)
static func note_laid() -> void:
	if not ON or _laid.is_empty() or Game.level == null or not Game.level.is_inside_tree() or Game.level.is_queued_for_deletion(): return
	for i in range(_laid.size() - 1, -1, -1):
		var n = _laid[i][1]
		if is_instance_valid(n) and not n.is_queued_for_deletion() and not _laid[i][2].get("taken", false): continue
		if not (Game.data.get("laid") is Array): Game.data["laid"] = []
		Game.data.laid.append(_laid[i][0])
		_laid.remove_at(i)

# ---------------------------------------------------------------- the outro
## (before story.gd's own save in the same call)
func _boss_down(boss_name: String) -> void:
	if boss_name == "CRANE BOT" and Game.story and Game.story._cuts_on(): Game.data["s207_cut"] = "outro"

# ---------------------------------------------------------------- the window closed
static func started() -> void:
	_loaded = true
	if ON: _clear_laid()

func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_CLOSE_REQUEST and what != NOTIFICATION_APPLICATION_PAUSED \
		and not (what == NOTIFICATION_APPLICATION_FOCUS_OUT and OS.has_feature("web")): return
	if not ON or not _loaded or Game.data == Game.FRESH: return     # (the title, or a Quit to Title under way: the data is blank)
	Game.save()
