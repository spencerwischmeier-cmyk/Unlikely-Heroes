extends RefCounted
## CRANE INTRO: Vesk and Dodger step into the Crane Yard. A big empty yard with one big empty spot.
## card47 (Spencer 2026-12-07: a big-boss intro in the style of the freeze-frame boss reveals of the
## big co-op looter-shooter series he named; technique only, all content original). Pacing, slowest first:
##   build-up   the empty spot; Grudd on the yard PA orders Unit Seven down; three horn blasts, each cut
##              closer; the light drops as the shadow ring opens; look up
##   reveal     the real Crane Bot (story.gd's boss) falls onto its mark; dust; the comedy beat (it's looking
##              at us); Vesk cracks his knuckles
##   signature  low hero angle, it rears its boom and roars; at the peak the frame FREEZES (boss_card.gd):
##              Grudd nameplate on chains, inspection tag, stamp, music sting
##   release    it un-freezes mid-roar, the boss theme hits, the camera hands straight over to the player,
##              Dodger's last line runs into the fight (no talking after the card)
## The boss is held in its pre-roar pose while the heroes talk (its intro timer is pinned by a track).
## `--no-card47` plays the previous version of this scene. Anchored on the arena island rect and the player's
## entry point.

var C: Node
const BossCard := preload("res://scripts/cutscene/boss_card.gd")
const Old := preload("res://scripts/cutscene/scene_crane_old.gd")

## card47: true when nothing solid sits between `a` and `b` (hits within `slack` metres of b don't count)
func _clear(a: Vector3, b: Vector3, slack := 1.5) -> bool:
	var sp := C.get_viewport().get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.collide_with_areas = false
	if Game.player: q.exclude = [Game.player.get_rid()]
	var hit := sp.intersect_ray(q)
	return hit.is_empty() or (hit.position as Vector3).distance_to(b) < slack

## card47: `off` (from `at`) swung around `at` by the smallest angle that gives a clear sightline
func _clear_off(at: Vector3, off: Vector3, slack := 1.5) -> Vector3:
	for k in [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.4, -1.4, 1.9, -1.9, 2.5, -2.5, PI]:
		var o := off.rotated(Vector3.UP, k)
		if _clear(at + o, at, slack) and _clear(at + o * 0.94, at, slack): return o
	return off

## card47: a close-up camera spot with a clear view of `look`: as given, else mirrored across `side`, else pulled in
func _unblock(pos: Vector3, look: Vector3, side: Vector3) -> Vector3:
	if _clear(pos, look, 0.5): return pos
	var m := pos - side * 2.0 * (pos - look).dot(side)
	if _clear(m, look, 0.5): return m
	return look + (pos - look) * 0.55

func run() -> void:
	if BossCard.off():
		var o := Old.new(); o.C = C; await o.run(); return
	var r: Rect2 = C.island_rect("arena", Rect2(-18, -112, 36, 30))
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	var story: Node = Game.story
	# (card47: the zone's own shift, as story.gd's boss_pos gets it; spread.at() picked another group's offset, so
	# --cut previews dropped the stand-in Crane Bot behind the arena fence)
	var Spread := preload("res://scripts/level/layout/spread.gd")
	var boss_pos := Vector3(0, 0, -102) + (Spread.offset("yard") if Spread.on() else Vector3.ZERO)
	if story and story.get("boss_pos") is Vector3 and is_instance_valid(story.get("boss")): boss_pos = story.boss_pos
	var p: Vector3 = Game.player.global_position if Game.player else Vector3(c.x, 0.1, r.end.y - 2)
	if not r.grow(2.0).has_point(Vector2(p.x, p.z)): p = Vector3(c.x, 0.1, r.end.y - 2)
	var fwd := Vector3(boss_pos.x - p.x, 0, boss_pos.z - p.z).normalized()
	if C.start_args.has("cut-log"): print("[card47] arena %s boss_pos %s player %s" % [r, boss_pos, p])
	var side := fwd.cross(Vector3.UP).normalized()
	# a few steps in from where the player stopped, so the drop has room
	var stand := p + fwd * 1.5
	var vesk: Node3D = C.make_vesk(stand - fwd * 2.5, atan2(fwd.x, fwd.z))
	var dodger: Node3D = C.make_dodger(stand + side * 1.1 + Vector3(0, 1.8, 0) - fwd * 2.8, atan2(fwd.x, fwd.z))
	var boss: Node3D = story.boss if story and is_instance_valid(story.get("boss")) else null
	var preview: Node3D = null
	if boss == null and C.start_args.has("cut"):
		# --cut=crane_intro preview (no story running): a stand-in Crane Bot
		preview = load("res://scripts/cranebot.gd").new(); preview.combat = Game.combat; preview.player = Game.player
		C.actor(preview, Vector3.ZERO); boss = preview

	# 1. establishing: high over the yard, craning down toward the heroes walking in
	C.cut(c + Vector3(-14, 16, 10), c + Vector3(0, 0, 4), 50.0)
	C.move(stand - fwd * 6 + side * 4 + Vector3(0, 3.2, 0), boss_pos + Vector3(0, 0.5, 0), 7.5, 46.0, Tween.TRANS_CUBIC)
	C.tw(C, "fade", 0.0, 0.8)
	C.walk(vesk, stand, 1.6)
	C.tw(dodger, "global_position", stand + side * 1.1 + Vector3(0, 1.8, 0), 2.5)
	C.fx(func(): Snd.loop("wind_loop", true, -10))
	await C.wait(1.0)
	await C.say("cs_ci_dodger_1", 0.3)
	vesk.play("idle", 0.3)
	# 2. over the shoulder: the empty spot, in focus far away
	C.ots(vesk, boss_pos + Vector3(0, 0.6, 0), -1.0, 38.0, 1.6, 1.7)   # (card47: the far shoulder, Dodger hovers on the near one)
	C.focus(0.8, stand.distance_to(boss_pos))
	vesk.look_point = boss_pos
	await C.say("cs_ci_vesk_1", 0.4)
	# 3. Grudd on the yard PA, before anything has arrived: he is talking to the sky
	C.live_label.text = "●  YARD PA  ·  FOREMAN'S OFFICE"
	C.tw(C, "live_a", 1.0, 0.3)
	C.cut(stand + fwd * 2.5 + side * 2.6 + Vector3(0, 1.2, 0), stand + side * 0.5 + Vector3(0, 1.5, 0), 40.0)
	C.move(stand + fwd * 2.2 + side * 2.2 + Vector3(0, 1.3, 0), stand + side * 0.5 + Vector3(0, 1.5, 0), 7.0)
	C.focus(0.4)
	C.auto_look = false
	vesk.look_point = boss_pos + Vector3(0, 6, 0); dodger.look_target = null
	C.tw(dodger, "orange", 0.8, 0.4)
	await C.say("cs_ci_grudd_1", 0.3)
	C.tw(dodger, "orange", 0.0, 0.3)
	C.tw(C, "live_a", 0.0, 0.4)
	C.auto_look = true
	dodger.act("shake")
	vesk.look_point = Vector3.INF
	await C.say("cs_ci_dodger_2", 0.2)
	C.focus(0.0)
	# 4. build-up: three horn blasts, three cuts, each closer on the empty spot; the light drops
	var sun: DirectionalLight3D = null
	for n in Game.main.find_children("*", "DirectionalLight3D", true, false): sun = n; break
	if sun:
		if C.sun_energy < 0.0: C.sun = sun; C.sun_energy = sun.light_energy
		C.tw(sun, "light_energy", C.sun_energy * 0.55, 3.6)
	var spot := boss_pos + Vector3(0, 0.3, 0)
	var back := (stand - boss_pos).normalized()
	var horns := [[back * 24.0 + side * 6.0 + Vector3(0, 9.0, 0), 44.0], [back * 12.0 - side * 4.0 + Vector3(0, 3.2, 0), 40.0],
		[back * 6.5 + side * 2.0 + Vector3(0, 2.2, 0), 38.0]]
	for i in 3:
		var h: Array = horns[i]
		var ho := _clear_off(spot, h[0])
		C.cut(spot + ho, spot, h[1])
		C.move(spot + ho * 0.94, spot, 1.15, (h[1] as float) - 2.0)
		C.fx(func(): Snd.at("crane_warn", spot + Vector3(0, 3, 0), -2.0 + i * 2.5, 0.0))
		C.tw(C, "shake", 0.15 + i * 0.2, 0.05)
		if i == 2:
			if story and story.has_method("drop_boss") and preview == null: story.drop_boss()
			elif preview: preview.spawn(boss_pos, r)
		await C.wait(1.15 if i < 2 else 0.6)
	# 5. look up: from the ground beside the ring, the Crane Bot falls into frame
	var low := boss_pos + _clear_off(boss_pos + Vector3(0, 0.6, 0), back * 7.0 + side * 3.0 + Vector3(0, -0.2, 0), 3.0) + Vector3(0, 0.6, 0)
	C.cut(low, boss_pos + Vector3(0, 14.0, 0), 58.0)
	vesk.look_point = boss_pos + Vector3(0, 8, 0)
	dodger.look_target = null
	dodger.act("shock")
	C.fx(func(): Snd.play("cutscenes_drop_whoosh", -2, 0.0))
	if boss:
		C.look_node = boss; C.look_off = Vector3(0, 2.0, 0)
	C.tw(C, "cam_fov", 64.0, 1.2)
	await C.wait(0.6)
	# from here its intro timer is pinned just under the fall: it lands, then holds its pose (no roar yet)
	if boss: C.tw(boss, "st_t", 2.9, 120.0)
	await C.wait(0.75)
	# it lands
	C.tw(C, "shake", 1.4, 0.05)
	C.tw(C, "white", 0.4, 0.05); C.tw(C, "white", 0.0, 0.4, 0.06)
	await C.wait(0.9)
	# 6. dust settles. "That crane is looking at us."
	C.look_node = null
	var cab := boss_pos + Vector3(0, 3.2, 0)
	if boss and boss.has_method("center"): cab = boss.center()
	C.cut(stand - fwd * 2.6 - side * 1.6 + Vector3(0, 1.7, 0), cab, 46.0)
	C.move(stand - fwd * 2.2 - side * 1.4 + Vector3(0, 1.75, 0), cab, 3.0, 42.0)
	await C.wait(0.8)
	var dpos: Vector3 = dodger.global_position
	C.cut(_unblock(dpos + fwd * 1.2 - side * 0.3, dpos, side), dpos, 32.0)
	C.focus(1.0)
	vesk.look_point = Vector3.INF
	await C.say("yard_intro_1", 0.2)
	C.cut(_unblock(stand + fwd * 1.4 + side * 0.4 + Vector3(0, 1.55, 0), stand + Vector3(0, 1.45, 0), side), stand + Vector3(0, 1.45, 0), 34.0)
	vesk.look_target = dodger
	await C.say("yard_intro_2", 0.2)
	# its eye comes up full on them
	C.cut(stand - fwd * 2.2 - side * 1.2 + Vector3(0, 1.9, 0), cab, 44.0)
	C.move(stand - fwd * 1.6 - side * 1.0 + Vector3(0, 1.9, 0), cab, 1.6, 36.0)
	C.focus(0.0)
	dodger.act("shock")
	vesk.look_target = null; vesk.look_point = cab
	await C.say("yard_intro_3", 0.3)
	# 7. "I'm retired, you know."
	C.cut(_unblock(stand + fwd * 1.3 - side * 0.5 + Vector3(0, 1.5, 0), stand + Vector3(0, 1.4, 0), side), stand + Vector3(0, 1.4, 0), 32.0)
	C.focus(1.0)
	vesk.gesture("cs_stomp", 0.25, "idle")
	await C.say("cs_ci_vesk_2", 0.15)
	# 8. signature: low hero angle, it rears its boom and roars; freeze at the peak
	C.focus(0.0)
	var hero := cab + _clear_off(cab, boss_pos + back * 9.5 - side * 2.4 + Vector3(0, 0.45, 0) - cab, 3.0)
	C.cut(hero, cab + Vector3(0, 1.0, 0), 46.0)
	C.move(hero + (boss_pos - hero).normalized() * 1.6 + Vector3(0, 0.1, 0), cab + Vector3(0, 1.4, 0), 1.4, 40.0, Tween.TRANS_CUBIC, Tween.EASE_OUT)
	if boss: C.setv(boss, "st_t", 2.45)   # let go: the roar starts at 2.2, the boom peaks at 1.5
	var waited := 0.0
	while boss and is_instance_valid(boss) and float(boss.st_t) > 1.62 and waited < 1.6 and not C.ffwd():
		await C.wait(0.02); waited += 0.02
	if not C.ffwd():
		if BossCard.off() or boss == null:
			C.show_boss("CRANE BOT", "Heavy lifter. Unit Seven. Hates weekends.", 2.6)
			C.fx(func(): Snd.play("cutscenes_boss_sting", -3, 0.0))
			await C.wait(2.6)
		else:
			var card := BossCard.new()
			card.setup(C, boss, {title = String(boss.get("NAME") if boss.get("NAME") else "CRANE BOT"),
				plate = "GRUDD INDUSTRIES  ·  CRANE UNIT 07  ·  40 TON CLASS",
				tag_head = "SAFETY INSPECTION", tag = ["Lifts forty tons.", "Drops them on purpose."], stamp = "NOPE"})
			C.root_ui.add_child(card)
			C.root_ui.move_child(card, C.flash.get_index())
			await C.wait(BossCard.LEN)
	# 9. release: it un-freezes mid-roar, the boss theme hits, hand straight over
	C.fx(func(): Snd.music("boss", 0.25))
	C.tw(C, "shake", 0.9, 0.05)
	await C.wait(0.7)
	vesk.look_point = Vector3.INF
	if Game.player:
		Game.player.global_position = stand + Vector3(0, 0.05, 0)
		# (face70: the player's facing is face_yaw on its model, and the camera's yaw drives the controls; turning the
		# player body itself added a half turn on top, so Vesk ran backwards into the fight)
		var yaw := atan2(fwd.x, fwd.z)
		Game.player.face_yaw = yaw
		if "yaw_pop" in Game.player: Game.player.yaw_pop = 0.0
		if Game.cam: Game.cam.yaw = yaw
	C.cut(stand - fwd * 4.5 + Vector3(0, 2.4, 0), boss_pos + Vector3(0, 1.5, 0), 55.0)
	C.fx(func(): Game.say("cs_ci_dodger_3", true))
	await C.wait(0.2)
