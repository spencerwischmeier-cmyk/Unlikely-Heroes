extends Node
## respawn323: dying and coming back feels fair (level 1). `--no-respawn323` turns it off; `--respawn323-probe`
## (respawn323_probe.gd) dies 5 times in a row in a fight, then falls, and logs the whole death-to-control flow.
##
## Found with the probe (every story fight, the Crew Chief and the Crane Bot, 5 deaths in a row + a fall):
##  - FACE   resp201 turns the camera toward the fight, but Vesk's body kept the facing he had when he went down, so
##           in ~70% of deaths he came back facing the camera (body 100-180 deg off the view). Now he faces the way the
##           camera looks when he is back (the set pieces' own start facing is the camera's facing there too).
##  - WAVE   the next wave's timer kept running under the knockout fade, so a wave could drop in while the screen was
##           black or in the first second back (plaza: 1 -> 6 bots across a death; terrace: 4 spawned in the first
##           3 s). The wave timer now holds from the knockout until HOLD s after the player has Vesk again.
##  - ROOM   resp201 hops bots off the checkpoint when Vesk is put there, ~0.7 s before the player can move; a bot
##           that walked back (terrace: one at 2.5 m every time) was on top of him at control. The same hop runs again
##           at control.
##  - LINE   (setpieces.gd) the yard gate's opening Dodger line replayed on every retry: now only the first try.
## The fight itself is not reset by a death (bots keep their health, waves carry on), sprockets and finds are kept:
## both by design ("PATCHED UP ... Sprockets and finds kept"), and unchanged. Difficulty and the cover time unchanged.

const HOLD := 1.0
const ROOM := 6.0

static var _on := -1
static func on() -> bool:
	if _on < 0: _on = 0 if OS.get_cmdline_user_args().has("--no-respawn323") else 1
	return _on == 1

var down := false        # from going down (knockout) until HOLD s after control
var back := false        # put back at the checkpoint, waiting for control
var after := -1.0

func _ready() -> void:
	if not on(): set_physics_process(false); return
	Game.player_downed.connect(func(): down = true; after = -1.0)
	Game.player_respawned.connect(_on_respawn)

func _on_respawn(_p: Vector3) -> void:
	back = true
	call_deferred("_face")     # (after resp201's own deferred turn toward the fight)

func _face() -> void:
	var pl = Game.player
	var cam = Game.cam
	if pl == null or cam == null or not ("yaw" in cam): return
	pl.face_yaw = float(cam.yaw)
	if "yaw_pop" in pl: pl.yaw_pop = 0.0

func _physics_process(dt: float) -> void:
	if back and not Game.input_locked:
		back = false
		_room()
		if down: after = 0.0
	if after >= 0.0:
		after += dt
		if after >= HOLD: after = -1.0; down = false
	if down: _hold_wave()

func _hold_wave() -> void:
	var st = Game.story
	if st == null or not st.active: return
	if st.alive.size() <= 1 or not st.guards_due.is_empty(): st.wave_delay = maxf(st.wave_delay, 0.3)

func _room() -> void:
	var pl = Game.player
	if pl == null: return
	var at: Vector3 = pl.global_position
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead") or not b.has_method("_startle"): continue
		var d: Vector3 = (b as Node3D).global_position - at
		if absf(d.y) > 3.0: continue
		d.y = 0
		if d.length() > ROOM: continue
		if b.has_method("can_startle") and not b.can_startle(): continue
		b._startle(d.normalized() if d.length() > 0.05 else Vector3.FORWARD, 1.0)
