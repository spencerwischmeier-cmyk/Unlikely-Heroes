extends Node
## grab400: picking things up feels good. Off with `--no-grab400`. Logger: grab400_log.gd (`--grab400-log=<tsv>`), report in
## /mnt/project-files/manager/grab400/report.md. On top of collect324 (dropped pickups: head bounce, fast passes, walls, sound throttle),
## pickup261 (drop landings) and wallet313 (falls). Found with the logger:
##   - Sprockets laid out in the level (DocksAnim container tops, GardenLife, TerraceLife, MastFX ring) have no pull at all: Vesk has to
##     touch a 1.25-1.3 m sphere, so a run that passes 1.5 m off a line of them leaves them behind, while a dropped sprocket flies in from 10 m.
##     Now a laid sprocket within PULL_R m (x Scrap Magnet) and level with Vesk is drawn in with an ease (slow start, quick finish); the
##     owner's own touch test still takes it, so amounts, saves (mast_sprocket ids) and sounds stay the owner's. One that loses Vesk glides home.
##   - The collect sound had no ladder outside combat.gd: laid sprockets played nut_pickup at a random pitch (+-0.15 to 0.18), so a line of
##     them sounded random and often went down. combat.gd's own ladder counted every sprocket but only every 55 ms one is heard, so heard
##     notes skipped steps. Now every nut_pickup goes through one ladder (Snd.play hook, `ladder`): each heard note is one step up, the run
##     breaks after WINDOW ms without one, the top holds.
##   - A docks sprocket left with a rise-and-shrink and no sparks; the others spark. It now gets the same small gold sparks.
## Amounts, drop rates, radii of drops and the HUD are unchanged.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-grab400")
static var DEBUG: bool = OS.get_cmdline_user_args().has("--grab400-debug")
static var LOG: bool = false          # set by grab400_log.gd
static var snd_log: Array = []        # [process frame, msec, pitch base, pitch var] for every nut_pickup heard (when LOG)
static var base := 1.0
static var _chain := -1
static var _last := -100000
const WINDOW := 600        # ms between heard notes that still counts as one run
const STEP := 0.04
const CAP := 20
const PULL_R := 2.0        # m, from Vesk's centre (owner test points), x combat.magnet
const PULL_DY := 1.6        # m, how far above/below Vesk's centre a laid sprocket is pulled from
## the HUD sprocket counter rolls up at this rate x the gap (hud.gd had 8: done in ~0.3 s while the flyers land at 0.55-0.65 s;
## 3 rolls it over most of their flight)
const HUD_RATE := 3.0
## owner node name -> height of the owner's touch point above Vesk's feet (where the pull aims the sprocket's own test point)
const OWNERS := { "DocksAnim": 0.4, "MastFX": 0.6, "GardenLife": 0.9, "TerraceLife": 0.9 }

var _box := {}           # owner name -> { n, ms, box }
var _pulling := {}       # owner name -> a sprocket of it moved last frame
var stats := { pulled = 0, home = 0, blocked = 0, docks_sparks = 0 }
var _cost_on := OS.get_cmdline_user_args().has("--grab400-cost")
var _cost_us := 0
var _cost_n := 0
var _cost_t := 0.0

## Snd.play hook for "nut_pickup": sets `base` to the pitch to play and returns a token spread (Snd.play still adds its level jitter, as
## it does for any spread above 0). Off, the caller's own random pitch is drawn here instead of in Snd.play, so the logger sees it.
static func ladder(pitch_base: float, pitch_var: float) -> float:
	if not ON:
		base = pitch_base + randf_range(-pitch_var, pitch_var)
		if LOG: snd_log.append([Engine.get_process_frames(), Time.get_ticks_msec(), base])
		return 0.0001 if pitch_var > 0.0 else 0.0
	var now := Time.get_ticks_msec()
	_chain = _chain + 1 if now - _last < WINDOW else 0
	_last = now
	base = 1.0 + minf(_chain, CAP) * STEP + randf_range(-0.01, 0.01)
	if LOG: snd_log.append([Engine.get_process_frames(), now, base])
	return 0.0001

static var _born := 0.0      # s, when this level's grab400 started (debug line)
func _ready() -> void:
	process_priority = 205
	_born = Time.get_ticks_msec() / 1000.0

static var _owners := {}
static var _scan_ms := -100000
static var _level_id := 0             # the level _owners was looked up in
static var OWN508: bool = not OS.get_cmdline_user_args().has("--no-own508")
## the owner node by name, wherever the areas put it. One walk of the level finds all four (after the build, again at most once a
## minute if one went away); a name that isn't there is simply skipped. own508: a new level (Continue, New Game, Restart) is
## walked at once. The minute's wait used to hold there too, so after a quick Continue no laid sprocket was drawn in until it was
## over, and the old level's owners stayed on the list. `--no-own508` = as before.
static func owner_of(nm: String) -> Node3D:
	var o = _owners.get(nm)
	if o != null and is_instance_valid(o) and (o as Node).is_inside_tree(): return o
	if Game.level == null: return null
	var fresh: bool = Game.level.get_instance_id() != _level_id
	if not fresh and o == null: return null   # looked already: not in this level
	if Time.get_ticks_msec() - _scan_ms < 60000 and not (OWN508 and fresh): return null
	_scan_ms = Time.get_ticks_msec()
	_level_id = Game.level.get_instance_id()
	_owners.clear()
	var stack: Array = [Game.level]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if OWNERS.has(String(n.name)) and n is Node3D and n.get("sprockets") is Array: _owners[String(n.name)] = n
		if _owners.size() == OWNERS.size(): break
		if n.get_child_count() < 400 or n == Game.level: stack.append_array(n.get_children()); continue
		if DEBUG: print("[grab400] %s has %d children" % [n.name, n.get_child_count()])
		if OWN508:      # a very full node (the docks area has grown past 400): not walked, but asked for them by name
			for k in OWNERS:
				var c := n.get_node_or_null(NodePath(k))
				if c is Node3D and c.get("sprockets") is Array: _owners[k] = c
	if DEBUG: print("[grab400] level %d: %d owners found (%s) %.1f s into it" % [_level_id, _owners.size(), ", ".join(_owners.keys()), Time.get_ticks_msec() / 1000.0 - _born])
	var r = _owners.get(nm)
	return r if r != null else null

static func items(o: Node) -> Array:
	var a = o.get("sprockets")
	return a if a is Array else []

static func node_of(s: Dictionary) -> Node3D:
	var n = s.get("node", s.get("n"))
	if n == null or not is_instance_valid(n): return null
	return n if n is Node3D else null

func _process(dt: float) -> void:
	if not ON or Game.level == null: return
	var t0 := Time.get_ticks_usec()
	var pl = Game.player
	if pl == null: return
	var feet: Vector3 = pl.global_position
	var r: float = PULL_R * (float(Game.combat.magnet) if Game.combat and "magnet" in Game.combat else 1.0)
	var ok: bool = not Game.input_locked
	for nm in OWNERS:
		var o: Node3D = owner_of(nm)
		if o == null: continue
		var aim := feet + Vector3(0, float(OWNERS[nm]), 0)
		var all := items(o)
		# a box round the owner's sprockets (world space, grown by the pull reach), rebuilt when one is taken or moved: Vesk outside it costs one test
		var bx: Dictionary = _box.get(nm, {})
		var now := Time.get_ticks_msec()
		if bx.is_empty() or int(bx.n) != all.size() or _pulling.get(nm, false):
			var first := true; var ab := AABB()
			for s in all:
				var bn := node_of(s)
				if bn == null: continue
				if first: ab = AABB(bn.global_position, Vector3.ZERO); first = false
				else: ab = ab.expand(bn.global_position)
			bx = { n = all.size(), ms = now, box = ab.grow(r + 2.0) if not first else AABB(Vector3(1e9, 1e9, 1e9), Vector3.ZERO) }
			_box[nm] = bx
		if not (bx.box as AABB).has_point(aim):
			_pulling[nm] = false
			continue
		var moved := false
		for s in all:
			if s.get("taken", false):
				if nm == "DocksAnim" and not s.has("g4s"):
					s.g4s = true; stats.docks_sparks += 1
					var dn := node_of(s)
					if dn: FX.sparks(dn.global_position, Color(1.0, 0.8, 0.35), 6, 3.0)
				continue
			var n := node_of(s)
			if n == null or not n.is_inside_tree(): continue
			var w := n.global_position
			var d := w.distance_to(aim)
			if not s.has("g4p"):
				if not ok or d > r or absf(w.y - aim.y) > PULL_DY: continue
				if s.has("g4x") and Time.get_ticks_msec() < int(s.g4x): continue
				var q := PhysicsRayQueryParameters3D.create(w, feet + Vector3(0, 0.9, 0));   # line of sight to his chest, not to the aim point below it
				q.collision_mask = 1; q.exclude = [pl.get_rid()]
				var hit := pl.get_world_3d().direct_space_state.intersect_ray(q)
				if not hit.is_empty():
					if DEBUG: print("[grab400] blocked %s at %s by %s at %s" % [nm, w, hit.collider.get_path() if hit.collider else "?", hit.position])
					s.g4x = Time.get_ticks_msec() + 300; stats.blocked += 1; continue
				s.g4p = 0.0; s.g4o = s.pos; stats.pulled += 1
			var par := n.get_parent() as Node3D
			var inv := par.global_transform.basis.inverse() if par else Basis.IDENTITY
			var step := Vector3.ZERO
			if d > r + 1.5 or not ok:
				# lost him: glide back to its spot
				var home: Vector3 = s.g4o
				var lw := (par.global_transform * home) if par else home
				var back := lw - w; back.y = 0.0
				if back.length() < 0.05:
					s.pos = home; s.erase("g4p"); s.erase("g4o"); stats.home += 1; moved = true; continue
				step = back.limit_length(3.0 * dt)
				s.g4p = 0.0
			else:
				# eased: slow start, quick finish (the owner's touch test takes it once it's inside 1.25 m)
				s.g4p = float(s.g4p) + dt
				var v := minf(22.0, 4.0 + 60.0 * float(s.g4p) * float(s.g4p) + (r - d) * 4.0)
				step = (aim - w).limit_length(v * dt)
			var ls := inv * step
			s.pos = (s.pos as Vector3) + ls
			n.position += ls
			moved = true
		_pulling[nm] = moved
		if moved and nm == "DocksAnim" and "_spr_n" in o: o._spr_n = -1   # its phys303 box round the sprockets is rebuilt
	if _cost_on:
		_cost_us += Time.get_ticks_usec() - t0; _cost_n += 1; _cost_t += dt
		if _cost_t >= 10.0:
			print("[grab400] cost %.1f us/frame over %d frames; %s" % [float(_cost_us) / maxf(1, _cost_n), _cost_n, stats])
			_cost_us = 0; _cost_n = 0; _cost_t = 0.0
