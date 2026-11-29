extends RefCounted
## SHIFT WHISTLE: after the three dock turbines restart (story CUT_AFTER "turbines"). A quiet beat on
## Pier C between the action set pieces, before anyone has seen Grudd's face:
##   the last turbine spools up over the docks; Vesk turns over a plate he pulled off a scrapped crew bot
##   ("Triple bead weld. Nobody welds like this anymore." / "You do." / "Like I said. Nobody."); the bot's
##   little speaker crackles with a cheerful voice calling shift two to the mast and a factory whistle answers
##   from far across the clouds; Vesk stomps the speaker quiet; Dodger reads the inspection stamp ("Who
##   inspects the inspectors?") and Vesk gives him a long look; then the troubled turbine-crew line, the
##   Signal Mast pulsing on the horizon, and the walk to the powered cargo lift (where the Tow Line set
##   piece picks up). Replaces the zone's old clear lines (sky_turbines_done_*), which it reuses.
## Staged from level data: the last turbine, the pier_c island and the cargo lift mover (falls back to
## fixed spots). Ends with the player parked a few steps from the lift, facing it.
## Review alone: `-- --cut=shift --no-bots` (add `--cut-t=<s>` to seek). Off: `--no-cut-shift`.

const Props := preload("res://scripts/cutscene/props.gd")
const M := preload("res://scripts/mats.gd")
var C: Node
var bot_light: StandardMaterial3D
var stand_end := Vector3.INF
var end_yaw := 0.0

func run() -> void:
	var L = Game.level
	# anchors: the far turbine (Pier C), the cargo lift, the mast
	var tb := Vector3(73, 6, -43)
	if L and "turbines" in L and L.turbines.size() > 0:
		var best := -1e9
		for t in L.turbines:   # the turbine furthest out on the docks is Pier C's
			var n: Node3D = t.node
			if is_instance_valid(n) and n.global_position.x + n.global_position.y * 2.0 > best:
				best = n.global_position.x + n.global_position.y * 2.0; tb = n.global_position
		for t in L.turbines: t.spin = maxf(t.spin, 9.0)
	var lift := tb + Vector3(-13, 0, 0)
	if L and "movers" in L:
		for m in L.movers: if m.id == "cargo_lift": lift = m.a
	var mast: Vector3 = C.spot("mast_top", Vector3(14, 20, -34))
	var deck_y := tb.y
	# Vesk stands between the turbine and the lift, facing the lift (f); r is his right
	var f := Vector3(lift.x - tb.x, 0, lift.z - tb.z)
	var dist := f.length()
	f = f.normalized() if dist > 0.5 else Vector3(-1, 0, 0)
	var r := f.cross(Vector3.UP).normalized()
	var U := Vector3.UP
	var stand := _floor(tb + f * clampf(dist * 0.4, 3.5, 7.0), deck_y)
	var head := stand + U * 1.42
	var to_mast := Vector3(mast.x - stand.x, 0, mast.z - stand.z).normalized()
	if C.start_args.has("cut-log"): print("[shift] turbine %s lift %s stand %s mast %s" % [tb, lift, stand, mast])
	var vesk: Node3D = C.make_vesk(stand, atan2(f.x, f.z))
	var dpos := stand + f * 1.0 - r * 1.1 + U * 1.85
	var dodger: Node3D = C.make_dodger(dpos, atan2(-f.x + r.x, -f.z + r.z))
	# the scrapped crew bot, slumped at Vesk's front right, its little speaker facing him; its hard hat rolled off
	var bot_pos := _floor(stand + f * 1.0 + r * 1.35, deck_y)
	var bot: Node3D = C.actor(C.model("res://models/roller.glb"), bot_pos + U * -0.08, atan2(-f.x, -f.z))
	bot.scale = Vector3.ONE * 0.65
	bot.rotation.x = 0.35; bot.rotation.z = 0.25
	var hat: Node3D = C.actor(Props.hard_hat(0.26), bot_pos + f * 0.9 + r * 0.5 + U * 0.02, 0.6)
	hat.rotation.x = 0.5
	bot_light = M.glow(Color(1, 0.2, 0.1), 0.0)
	Props.sphere(bot, 0.06, bot_light, Vector3(0, 0.62, 0.46))
	Props.cyl(bot, 0.12, 0.03, M.std(Color(0.12, 0.12, 0.13), 0.6, 0.5), Vector3(0, 0.4, 0.52), Vector3(PI / 2, 0, 0))
	var bot_head := bot_pos + U * 0.4
	# the plate he pulled off it (in his left hand)
	var plate := _plate()
	var hand := _attach(vesk, plate)
	var hold: float = float(C.start_args.get("shift-hold", 1.6))   # cs_drink time where the hand is up at his chest
	vesk.gesture("cs_drink", 0.4, "idle"); vesk.hold_at = hold

	# 1. the last turbine spools up: from out over the clouds, crane down past the rotor to the pier
	Snd.loop("wind_loop", true, -12)
	var rotor_at := tb + U * 7.4
	C.cut(stand + f * 2.6 + r * 1.1 + U * 0.45, rotor_at, 50.0)
	C.move(stand + f * 3.4 + r * 1.6 + U * 0.9, rotor_at + U * -1.5, 7.0, 46.0)
	C.tw(C, "fade", 0.0, 1.0)
	C.fx(func(): Snd.at("mast_dish_powerup", tb + U * 6.0, -4))
	vesk.look_point = rotor_at; dodger.look_target = null
	dodger.look_dir = Vector2(0, 0.5)
	# Dodger swoops down into the shot from the rotor
	dodger.global_position = dpos + U * 4.0 + f * 2.0 + r * 2.0
	C.tw(dodger, "global_position", dpos, 2.6, 1.6, Tween.TRANS_CUBIC, Tween.EASE_OUT)
	await C.wait(2.4)
	await C.say("sky_turbines_done_1", 0.5)
	# 2. two-shot: Vesk, the scrapped bot at his feet, Dodger. He looks down at what's in his hand.
	var two := stand + f * 4.0 + r * 1.6 + U * 1.3
	C.cut(two, stand + f * 0.6 + U * 0.9, 42.0)
	C.move(two - f * 0.7, stand + f * 0.5 + U * 1.0, 5.0, 40.0)
	vesk.look_point = Vector3.INF; vesk.look_target = hand
	dodger.look_target = vesk
	C.auto_look = false
	await C.wait(1.4)
	# 3. the plate: insert, shallow focus, his thumb turns it over
	var hp: Vector3 = hand.global_position
	var ins := hp + f * 0.95 + r * 0.3 + U * 0.25
	C.cut(ins, hp, 32.0)
	C.focus(1.0)
	C.move(ins - f * 0.15, hp, 4.5, 28.0)
	C.tw(plate, "rotation:z", 0.35, 2.0, 0.3)
	var l1: float = C.say_async("cs_sh_vesk_1")
	await C.wait(l1 * 0.45)
	# up to his face for the second half of the line
	C.cut(head + f * 1.25 + r * 0.35, head, 32.0)
	C.focus(1.0)
	await C.wait(l1 * 0.55 + 0.5)
	# 4. "You do." Dodger, flat and sure
	var dv := (head - dpos).normalized()
	var dperp := dv.cross(U).normalized()
	C.cut(dpos + (dv * 2.2 + f * 1.8).normalized() * 4.2 + U * 0.2, dpos, 30.0)
	dodger.act("squint")
	await C.say("cs_sh_dodger_1", 0.9)
	# 5. a long beat on Vesk. He looks off over the clouds, not at either of them.
	C.cut(head + f * 1.15 - r * 0.45, head, 30.0)
	C.move(head + f * 0.95 - r * 0.35, head, 5.0, 28.0)
	vesk.look_target = null; vesk.look_point = stand + f * 20.0 + r * 14.0 + U * 2.0
	await C.wait(1.4)
	await C.say("cs_sh_vesk_2", 0.6)
	# 6. the bot's speaker crackles: a cheerful voice, nobody we've seen yet. Low, past the bot, up at Vesk.
	C.focus(0.6)
	var low := bot_head + f * 2.4 + r * 0.9 + U * -0.1
	C.cut(low, bot_head, 40.0)
	C.move(low + (bot_head - low) * 0.3, bot_head, 7.0, 36.0)
	C.fx(func(): Snd.at("cutscenes_radio_crackle", bot_head, -2))
	for i in 5: C.tw(bot_light, "emission_energy_multiplier", 6.0 if i % 2 == 0 else 0.5, 0.06, 0.1 + i * 0.12)
	C.tw(bot_light, "emission_energy_multiplier", 5.0, 0.2, 0.8)
	vesk.look_point = Vector3.INF; vesk.look_target = bot
	dodger.look_target = bot
	dodger.act("shock")
	await C.wait(0.9)
	var lg: float = C.say_async("cs_sh_grudd_1")
	await C.wait(lg * 0.6)
	# Vesk and Dodger lean in over it, from down by the bot
	C.cut(stand + f * 3.4 - r * 1.2 + U * 1.1, (stand + bot_pos) * 0.5 + U * 0.8, 44.0)
	C.focus(0.0)
	await C.wait(lg * 0.4 + 0.2)
	# 7. far off across the clouds, the mast answers with a factory whistle. Everybody looks.
	var far := stand - to_mast * 2.0 + U * 9.0
	C.cut(far, mast + U * -3.0, 16.0)
	C.move(far + U * 0.4, mast + U * -1.0, 4.0, 13.0)
	vesk.look_target = null; vesk.look_point = mast
	dodger.look_target = null; dodger.look_dir = Vector2(0, 0.2)
	C.turn_to(dodger, mast, 0.6)
	C.fx(func(): Snd.play("cutscenes_factory_whistle", -9, 0.0))
	C.fx(func(): FX.ring(mast + U * 2.0, Color(1, 0.55, 0.2), 6.0))
	await C.wait(3.4)
	# 8. Vesk stomps the speaker quiet (side on)
	var st := stand + f * 3.6 + r * 0.4 + U * 1.0
	C.cut(st, stand + f * 0.4 + r * 0.7 + U * 0.6, 42.0)
	vesk.hold_at = -1.0
	vesk.look_point = Vector3.INF; vesk.look_target = bot
	C.turn_to(vesk, bot_pos, 0.3)
	var gl: float = vesk.gesture("cs_stomp", 0.2, "idle")
	await C.wait(1.0 if gl > 0.0 else 0.45)   # the heel comes down about a second into cs_stomp
	C.fx(func(): Snd.at("impact_metal", bot_head, 0); Snd.at("chars_bot_break", bot_head, -4); FX.sparks(bot_head + U * 0.2, Color(1, 0.7, 0.3), 14, 5.0))
	C.setv(bot_light, "emission_energy_multiplier", 0.0)
	C.setv(C, "shake", 0.6)
	C.tw(bot, "rotation:x", 0.6, 0.15)
	dodger.act("hop")
	await C.wait(1.3)
	vesk.play("idle", 0.4)
	# 9. Dodger floats down over the plate in Vesk's hand and reads the back of it
	C.turn_to(vesk, stand + f * 3.0, 0.4)
	vesk.gesture("cs_drink", 0.4, "idle"); vesk.hold_at = hold
	await C.wait(1.2)
	var over: Vector3 = hand.global_position + U * 0.5 + f * 0.45
	C.tw(dodger, "global_position", over, 1.2)
	C.tw(plate, "rotation:z", PI, 0.6, 0.2)
	vesk.look_target = hand
	dodger.look_target = hand
	var ds := over + f * 2.0 - r * 0.9 + U * 0.15
	C.cut(ds, over + U * -0.25, 36.0)
	C.focus(0.7)
	await C.wait(1.0)
	var l2: float = C.say_async("cs_sh_dodger_2")
	await C.wait(l2 * 0.55)
	dodger.look_target = vesk
	C.tw(dodger, "tilt", Vector3(0, 0, 0.25), 0.4)
	await C.wait(l2 * 0.45 + 0.4)
	# 10. Vesk's long look at Dodger. No line.
	C.cut(head + f * 1.1 + r * 0.75 + U * 0.1, head + U * 0.02, 28.0)
	C.focus(1.0)
	C.move(head + f * 0.95 + r * 0.65 + U * 0.1, head + U * 0.02, 3.0, 26.0)
	vesk.look_target = dodger
	await C.wait(2.2)
	C.tw(dodger, "tilt", Vector3.ZERO, 0.4)
	C.tw(plate, "scale", Vector3.ONE * 0.001, 0.3, 0.6)   # into a pocket
	# 11. over his shoulder: the Signal Mast on the horizon, pulsing
	C.focus(0.0)
	C.auto_look = true
	vesk.look_target = null; vesk.look_point = mast
	C.turn_to(vesk, mast, 0.7)
	vesk.hold_at = -1.0; vesk.play("idle", 0.5)
	var ots := stand + to_mast * 2.6 + to_mast.cross(U) * 0.7 + U * 1.3
	C.cut(ots, head, 34.0)
	C.move(ots + to_mast * 0.4, head, 7.0, 32.0)
	C.tw(dodger, "global_position", stand + to_mast * 0.3 + to_mast.cross(U) * 1.2 + U * 1.9, 1.0)
	dodger.look_target = null
	C.fx(func(): FX.ring(mast + U * 2.0, Color(0.3, 0.95, 1.0), 4.0))
	var l3: float = C.say_async("sky_turbines_done_2")
	await C.wait(l3 * 0.5)
	C.cut(far + U * 0.6, mast, 14.0)
	C.move(far + U * 0.9, mast + U * 1.0, 4.0, 12.0)
	C.fx(func(): FX.ring(mast + U * 2.0, Color(0.3, 0.95, 1.0), 4.0))
	await C.wait(l3 * 0.5 + 0.4)
	C.cut(stand + f * 3.0 - r * 1.5 + U * 1.4, stand + U * 1.3 - r * 0.4, 40.0)
	dodger.look_target = vesk
	await C.say("sky_turbines_done_3", 0.4)
	# 12. "Ride home first." wide on the pier, the lift lit up ahead, and he sets off for it
	var wide := stand - f * 2.5 - r * 5.0 + U * 2.6
	C.cut(wide, stand + f * 3.0 + U * 0.8, 46.0)
	C.move(wide + f * 1.5 + U * 0.3, stand + f * 5.0 + U * 0.8, 6.0, 44.0)
	vesk.look_point = Vector3.INF; vesk.look_target = dodger
	C.turn_to(vesk, lift, 0.5)
	vesk.gesture("cs_beckon", 0.3, "idle")
	await C.say("cs_sh_vesk_3", 0.3)
	vesk.look_target = null; vesk.look_point = lift + U
	stand_end = _floor(lift - f * minf(4.5, dist * 0.5), deck_y)
	end_yaw = atan2(f.x, f.z)   # facing the lift (same convention as the level's start_yaw / respawn_yaw)
	var wd: float = C.walk(vesk, Vector3(stand_end.x, stand.y, stand_end.z), 2.2, "run")
	C.tw(dodger, "global_position", stand_end - r * 1.2 + U * 1.9, wd)
	await C.wait(minf(wd, 2.2) + 0.3)
	C.tw(C, "fade", 1.0, 0.5)
	await C.wait(0.55)

## the plate: brass, riveted, a stamp on the back
func _plate() -> Node3D:
	var p := Node3D.new()
	var brass := M.std(Color(0.72, 0.56, 0.3), 0.7, 0.45)
	Props.box(p, Vector3(0.2, 0.012, 0.13), brass, Vector3.ZERO)
	var dark := M.std(Color(0.25, 0.2, 0.15), 0.6, 0.5)
	for c in [Vector2(-0.085, -0.05), Vector2(0.085, -0.05), Vector2(-0.085, 0.05), Vector2(0.085, 0.05)]:
		Props.cyl(p, 0.007, 0.016, dark, Vector3(c.x, 0, c.y), Vector3.ZERO, -1.0, 8)
	Props.label(p, "CREW UNIT 4471\nTURBINE DETAIL", Vector3(0, 0.008, 0), 40, Color(0.2, 0.14, 0.08), 0.0016, Vector3(-PI / 2, 0, 0))
	Props.label(p, "INSPECTED\nAPPROVED", Vector3(0, -0.008, 0), 44, Color(0.55, 0.12, 0.08), 0.0016, Vector3(PI / 2, 0, 0))
	return p

## put a prop in Vesk's left hand (the one cs_drink raises when he stands); returns the node that follows the hand
func _attach(vesk: Node3D, prop: Node3D) -> Node3D:
	var sk: Skeleton3D = vesk.get("sk")
	if sk == null:
		C.actor(prop, vesk.global_position + Vector3(0.3, 1.0, 0.3)); return prop
	var ba := BoneAttachment3D.new(); ba.bone_name = "mixamorig_LeftHand" if sk.find_bone("mixamorig_LeftHand") >= 0 else "gun"; sk.add_child(ba)
	ba.add_child(prop)
	prop.position = Vector3(0, 0.1, 0.04)
	return prop

## a floor point near p at about height y (rays down; falls back to p)
func _floor(p: Vector3, y: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 3.0, p.z), Vector3(p.x, y - 2.0, p.z)); q.collision_mask = 1
	var hit := Game.main.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and hit.normal.y > 0.8 and absf(hit.position.y - y) < 1.5: return Vector3(p.x, hit.position.y, p.z)
	return Vector3(p.x, y, p.z)

func cleanup() -> void:
	# the player picks up where Vesk walked to: a few steps from the cargo lift, facing it
	if stand_end != Vector3.INF and Game.player and C.start_args.get("cut", "") != "shift" and _story_waiting():
		Game.player.global_position = stand_end + Vector3(0, 0.1, 0)
		Game.player.velocity = Vector3.ZERO
		var pl = Game.player
		if "face_yaw" in pl: pl.face_yaw = end_yaw
		if pl.get("cam") and "yaw" in pl.cam:
			pl.cam.yaw = end_yaw
			if pl.cam.has_method("snap"): pl.cam.snap(pl)

## true while the story is still waiting just after "turbines" (not mid-fight, not moved on: --story-auto
## keeps walking zones while a cutscene plays, so Vesk is only parked by the lift if nothing has happened since)
func _story_waiting() -> bool:
	var st = Game.story if "story" in Game else null
	if st == null or st.get("active") or st.get("finished"): return false
	var i: int = st.get("index")
	return i > 0 and i < st.zones.size() and st.zones[i - 1].id == "turbines"
