extends Node
## dodger235 (2026-12-11): Dodger stays in the picture during fights.
## The probe (dodger235_probe.gd, `--dodger235-probe` with `--enemy-test=zone --story-from=<zone> --et-bot`) found that in
## level 1 fights he spent 20-66% of the fight off screen: dodger_life keeps him a fixed 0.7-1.3 m to the camera's right of
## Vesk's head, but the fight camera sits over Vesk's shoulder (Vesk is already right of centre) and pulls in close, and
## every quick turn to a new target swings that spot further out, so he hung past the right edge or beside the lens. He
## rarely blocked the aim line, the camera or a bot (the existing line-of-fire / sight-line / lens clamps work).
## The fix gives dodger_life a fight spot worked out in the camera's own space each frame (`life.fight_goal`, blended in
## by `life.fight_k` BEFORE its line-of-fire, camera sight-line, lens, face and wall clamps, so all of those still win):
##   beside Vesk at his depth, on the outer side of him (away from the crosshair, so never across the shot or the line to
##   the target), about 0.85 m out and a little above his head, but kept inside the middle 62% of the picture across and
##   never closer to the crosshair than 10%; when the edge clamps him in he rides higher, over Vesk's shoulder.
## It eases in over ~0.6 s when a fight starts (FightReward, a bot within 22 m, or the boss close) and out over ~1.5 s
## after. Hiding from the boss, zips (the gate lock, pings) and everything outside fights are as before.
## CALLS: a Dodger fight call that waits in Snd's voice queue behind another line is dropped once its moment has passed
## (the probe caught the first Live Deck warning starting 4.3 s after the deck lit, when the first plates had already
## zapped; the deck's first tell is 2 s): warnings for a tell (deck, quake) after 2 s, other moment calls after 3 s, and a
## first-sighting "how to beat it" call once no bot of that kind is left (else after 8 s). Nothing else in voice176's
## budget changes. The HUD banner still teaches the deck.
## Body position only: never his eye colour, no new lines or nodes. `--no-dodger235` leaves it out (`--no-dodger235-calls`
## keeps the positioning and leaves the calls alone).
const LAT := 0.85          # m beside Vesk
const X_MAX := 0.62        # of the half-width
const X_MIN_M := 0.75      # m off the crosshair ray at Vesk's depth (the shots pass there)
const UP := 0.45
const UP_CLAMPED := 0.8
var d: Node = null
var life: RefCounted = null
var side := 1.0
var k := 0.0
var stats := {fight_s = 0.0, clamped = 0, dropped = 0, dodged = 0}
var ev := {}               # combat event kind -> time
var do_calls := not OS.get_cmdline_user_args().has("--no-dodger235-calls")
const TELL_CALLS := ["boss_deck", "boss_quake"]

static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-dodger235")

func _ready() -> void:
	process_priority = -50      # before systems/dodger.gd runs the follow this frame
	if do_calls: Game.combat_event.connect(func(kind, _at): ev[String(kind)] = _now())

func _now() -> float: return preload("res://scripts/level/f939/f939.gd").sec()

## the combat event a queued Dodger call answers ("dodger_<voice kind>[First]_<n>", systems/dodger.gd CALL_VOICE)
func _kind_of(id: String) -> String:
	var cv = d.get("CALL_VOICE") if d else null
	if not (cv is Dictionary) or not id.begins_with("dodger_"): return ""
	for k in cv:
		var v := String(cv[k])
		if id.begins_with("dodger_%s_" % v) or id.begins_with("dodger_%sFirst_" % v): return String(k)
	return ""

func _stale_calls() -> void:
	var q = Snd.get("voice_queue")
	if not (q is Array) or (q as Array).is_empty(): return
	for id in (q as Array).duplicate():
		var kind := _kind_of(String(id))
		if kind == "" or not ev.has(kind): continue
		var age := _now() - float(ev[kind])
		var late := age > (2.0 if kind in TELL_CALLS else 3.0)
		if kind.ends_with("_seen"): late = age > 8.0 or not _alive(kind)
		if late:
			(q as Array).erase(id); stats.dropped += 1
			if OS.get_cmdline_user_args().has("--dodger235-log"): print("[dodger235] dropped late call %s (%.1f s after %s)" % [id, age, kind])

func _alive(kind: String) -> bool:
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead"): continue
		if kind != "plated_seen" or b.get("plated") == true: return true
	return false

func _fight(pl: Node3D) -> bool:
	var fr: Node = Game.main.get_node_or_null("FightReward") if Game.main else null
	if fr != null and fr.get("in_fight") == true: return true
	if is_instance_valid(life.get("_bot")): return true
	if preload("res://scripts/level/dodger498/dodger498.gd").running(): return true   # dodger498: a City Run's clock is going
	var bs = Game.story.get("boss") if Game.story else null
	if bs == null: bs = get_tree().get_first_node_in_group("boss")   # f855: --enemy-test=boss drops a crane the story doesn't know; he flew his calm spots through those fights
	return is_instance_valid(bs) and bs is Node3D and not bs.get("dead") and (bs as Node3D).global_position.distance_to(pl.global_position) < 60.0

func _process(dt: float) -> void:
	if d == null or not is_instance_valid(d):
		d = Game.main.get_node_or_null("Dodger") if Game.main else null
		if d == null: return
	if do_calls: _stale_calls()
	life = d.get("life")
	var pl: Node3D = Game.player
	if life == null or pl == null: return
	var cam := get_viewport().get_camera_3d()
	var want := 0.0
	if cam and d.state == "follow" and not Game.input_locked and _fight(pl): want = 1.0
	k = move_toward(k, want, dt / (0.6 if want > k else 1.5))
	life.fight_k = smoothstep(0.0, 1.0, k)
	if k <= 0.0 or cam == null: return
	stats.fight_s += dt * want
	life.fight_goal = _spot(cam, pl)
	# dodger_life's own line-of-fire rule slides him to ITS side of the shot: make that the same side
	if want > 0.0 and k > 0.5: life.side = side

## the fight spot, in the camera's space: beside Vesk at his depth, on his outer side, inside the picture
func _spot(cam: Camera3D, pl: Node3D) -> Vector3:
	var head := pl.global_position + Vector3(0, 1.55, 0)
	var xf := cam.global_transform
	var h := xf.affine_inverse() * head
	var dz := maxf(-h.z, 0.5)
	var ty := tan(deg_to_rad(cam.fov) * 0.5)
	var sz := get_viewport().get_visible_rect().size
	var tx := ty * (sz.x / sz.y if sz.y > 1.0 else 16.0 / 9.0)
	var hr := h.x / dz
	if absf(hr) > 0.06 * tx: side = signf(hr)          # outer side of Vesk (away from the crosshair); keeps the last one near centre
	var zt := maxf(dz, 2.4)
	var r := hr + side * LAT / zt
	var lim := X_MAX * tx
	var up := UP
	if absf(r) > lim:
		up = lerpf(UP, UP_CLAMPED, clampf((absf(r) - lim) * zt / LAT, 0.0, 1.0))
		r = signf(r) * lim
		stats.clamped += 1
	if absf(r) * zt < X_MIN_M: r = side * X_MIN_M / zt
	var yr := (h.y + up) / zt
	# not over a bot further away (he'd hide it): rise over it, or drop under it if there's no room above
	var inv := xf.affine_inverse()
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead"): continue
		var bl: Vector3 = inv * ((b as Node3D).global_position + Vector3(0, 0.6, 0))
		if -bl.z < zt + 0.5: continue
		var bx := bl.x / -bl.z; var by := bl.y / -bl.z
		var rad := 0.9 / -bl.z + 0.35 / zt                    # the bot's size on screen plus his
		if absf(bx - r) < rad and absf(by - yr) < rad:
			stats.dodged += 1
			yr = by + rad if by + rad < ty * 0.6 else by - rad
	yr = minf(yr, ty * 0.6)                                    # never in the top fifth of the picture
	return xf * Vector3(r * zt, yr * zt, -zt)
