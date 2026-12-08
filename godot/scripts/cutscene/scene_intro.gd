extends RefCounted
const S := preload("res://scripts/level/layout/spread.gd")   # original positions -> spread-out level
## INTRO: "Clocking In". The sky city from far out, the docks waking up, out to the junkyard where
## Vesk enjoys his coffee and ignores customers. 7:59:57... 8:00:00: a distant voice says "clock in",
## the coffee maker punches a time card, bots all over town put on hard hats and go haywire, a roller
## eats Vesk's chair, and Dodger zooms off to find the signal and crashes on the scrap pile (where the
## level picks him up). Anchors: porch chair, workbench gear, Dodger crash spot, mast top, start_pos,
## and the plaza / pier_a island rects.
## intro37 (2026-12-05, `--no-intro37` restores the old cut): the opening ran 172 s before the first input, too long
## for a first-time (phone) player. Same build-up and beats, less dead air: shorter holds and lead-ins, the narrator's
## "every morning" line folded into the docks shot (intro_02 names the docks anyway), the second "contentment" line (the
## sip) and the second "I'm retired" line (day off) dropped from the scene, Dodger's arrival now IS the customer-at-the-
## gate gag, and Gizmart's "self-employed" pair moved into play: Dodger's scrap-pile/day-off exchange and Gizmart's lines
## play once in the game itself (systems/landmark_banter.gd, spots i37_*). About 115 s on the cutscene clock.

const Props := preload("res://scripts/cutscene/props.gd")
const BotLife := preload("res://scripts/cutscene/bot_life.gd")
var C: Node
var i37 := not OS.get_cmdline_user_args().has("--no-intro37")
## cine42: filmed on the movie set (C.stage), with coverage instead of long drifts: an establishing wide of the porch,
## singles and over-the-shoulders for the gate exchange, look-and-reveal around the 8:00 signal, reaction inserts.
var cine := false

## cine42: the opening's movie set. The porch and yard in full, the docks, plaza and mast where the montage films,
## and the rest of the city as a far backdrop for the flyover (small far-off pieces left out).
func dress(set_: Node3D) -> void:
	var chair_pos: Vector3 = C.spot("porch_chair_pos", S.at(Vector3(-2.5, 0.4, 93.5)))
	var chair: Node3D = Game.level.find_child("porch_chair", false, false) if Game.level else null
	if chair: chair_pos = chair.global_position
	set_.dress(chair_pos + Vector3(0, 0, -10), 60.0)
	set_.dress(C.island_center("pier_a", S.at(Vector3(38, 0, 26))), 40.0)
	set_.dress(C.island_center("plaza", S.at(Vector3(0, 0, 30))), 45.0)
	set_.dress(C.spot("mast_top", S.at(Vector3(14, 20, -34))), 30.0)
	var g := _gizmart_spot()
	if not g.is_empty(): set_.dress(g[0], 18.0)
	set_.dress(chair_pos, 900.0, 0.02)

func run() -> void:
	var chair_pos: Vector3 = C.spot("porch_chair_pos", S.at(Vector3(-2.5, 0.4, 93.5)))
	var porch_y := 0.4
	var bench: Vector3 = C.spot("gear_pos", S.at(Vector3(3.6, 1.45, 94)))
	var crash: Vector3 = C.spot("dodger_crash_pos", S.at(Vector3(-12.5, 2.4, 74.5)))
	var mast: Vector3 = C.spot("mast_top", S.at(Vector3(14, 20, -34)))
	var start: Vector3 = Game.level.start_pos if Game.level else S.at(Vector3(0, 0.5, 91))
	var plaza: Vector3 = C.island_center("plaza", S.at(Vector3(0, 0, 30)))
	var pier: Vector3 = C.island_center("pier_a", S.at(Vector3(38, 0, 26)))
	var chair: Node3D = Game.level.find_child("porch_chair", false, false) if Game.level else null
	if chair: chair_pos = chair.global_position
	var level_chair := chair
	cine = C.stage != null
	var bench_top := bench.y - 0.05
	# actors: seated with the real chair clip when it exists, else the procedural fold
	var vesk: Node3D = C.make_vesk(chair_pos, PI)
	_hero = vesk
	# (cine: 0.52 left him hovering a hand's width over the seat with his feet off the porch once his pose stopped
	# drifting; 0.26 sits him on the cushion with his boots down)
	var sit_off := Vector3(0, 0.26 if cine else 0.52, 0.12) if vesk.can_sit() else Vector3(0, 0.27, 0.06)
	vesk.global_position = chair_pos + sit_off
	if vesk.can_sit():
		vesk.play("cs_sit_drink", 0.0)
	else:
		vesk.sit = 1.0; vesk.slump = 1.0
	vesk.hold_mug(true)
	# camera heights for the seated shots (the real sitting clip sits him up on the chair)
	var seat: Vector3 = chair_pos + Vector3(0, (0.24 if cine else 0.5) if vesk.can_sit() else 0.0, 0)
	var dodger: Node3D = C.make_dodger(S.at(Vector3(-30, 9, 70)), PI * 0.5)
	var coffee: Node3D = C.actor(Props.coffee_maker(), Vector3(bench.x + 0.95, bench_top, bench.z + 0.05), PI + 0.25, true)
	var toaster: Node3D = C.actor(Props.toaster(), Vector3(bench.x - 0.75, bench_top, bench.z + 0.1), PI - 0.2, true)
	if cine: _on_bench(toaster, coffee)
	var roller: Node3D = C.actor(C.model("res://models/roller.glb"), S.at(Vector3(-14, 0.0, 86)), 0.0)
	var roller2: Node3D = C.actor(C.model("res://models/roller.glb"), S.at(Vector3(15, 0.0, 76)), 0.0)
	var hornet: Node3D = C.actor(C.model("res://models/hornet.glb"), S.at(Vector3(-30, 7, 80)), PI * 0.5)
	# town bots for the montage: a dock worker and a mail hornet, hats ready to pop on
	var dock_bot: Node3D = C.actor(C.model("res://models/roller.glb"), pier + Vector3(-3, 0, 2), 1.2)
	var mail_bot: Node3D = C.actor(C.model("res://models/hornet.glb"), plaza + Vector3(4, 3.2, 6), -0.6)
	for b in [roller, roller2, hornet, dock_bot, mail_bot]: BotLife.add_to(b)   # rolling balls, buzzing wings
	var hats := []
	# (cine: no hard hats on the town bots: the coffee maker's tiny one is the joke; on the bots they read as nothing)
	for b in ([] if cine else [dock_bot, mail_bot, roller]):
		var h: Node3D = Props.hard_hat(0.28 if b != mail_bot else 0.22)
		h.position = Vector3(0, 1.05 if b != mail_bot else 0.55, 0); h.scale = Vector3.ONE * 0.001
		b.add_child(h); hats.append(h)

	# 1. the sky city, from far out
	Snd.loop("wind_loop", true, -12)
	if cine:
		# a crane move out of the clouds: high and far, sinking and pushing in towards the city (title card over it),
		# then a second angle, low and from the side, trucking past the towers
		C.sway = 0.3
		C.cut(S.at(Vector3(46, 78, 215)), S.at(Vector3(2, 14, 30)), 52.0)
		C.move(S.at(Vector3(30, 40, 150)), S.at(Vector3(0, 4, 40)), 5.0, 44.0, Tween.TRANS_SINE, Tween.EASE_OUT)
		C.tw(C, "fade", 0.0, 2.2)
		C.show_location("SKYHARBOR", "Planet 1  ·  The sky city  ·  Golden hour", 5.0)
		var l1: float = C.say_async("intro_01")
		await C.wait(4.4)
		C.cut(S.at(Vector3(-62, 20, 126)), S.at(Vector3(-4, 8, 40)), 40.0)
		C.move(S.at(Vector3(-36, 24, 112)), S.at(Vector3(-2, 8, 40)), 6.0, 36.0, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
		await C.wait(maxf(1.0, l1 + 0.3 - 4.4))
		C.sway = 1.0
	else:
		C.cut(S.at(Vector3(34, 46, 175)), S.at(Vector3(4, 4, 30)), 48.0)
		C.move(S.at(Vector3(22, 30, 138)), S.at(Vector3(0, 2, 40)), 11.0 if i37 else 15.0, 44.0)
		C.tw(C, "fade", 0.0, 2.2 if i37 else 3.0)
		C.show_location("SKYHARBOR", "Planet 1  ·  The sky city  ·  Golden hour", 5.0)
		await C.wait(1.3 if i37 else 2.6)
		await C.say("intro_01", 0.3 if i37 else 0.6)
	# 2. low over the docks: airship moorings, cranes, a bot hauling crates (still a nice bot, for now)
	if cine:
		# a lateral truck low past the moorings: foreground structure slides by, the hauler bot crosses the frame
		C.cut(pier + Vector3(-17, 2.8, 12), pier + Vector3(-4, 2.0, 0), 42.0)
		C.move(pier + Vector3(-5, 3.4, 13), pier + Vector3(5, 1.6, -1), 3.6, 36.0, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	else:
		C.cut(pier + Vector3(-22, 7, 18), pier + Vector3(0, 1.5, 0), 46.0)
		C.move(pier + Vector3(-6, 4.5, 16), pier + Vector3(4, 1.0, -2), 5.0 if i37 else 9.0, 42.0)
	C.tw(dock_bot, "global_position", pier + Vector3(5, 0, 1), 9.0, 0.0, Tween.TRANS_LINEAR)
	var l2 := 0.0
	if i37:
		# "It has docks for airships," over the docks; "gardens on its rooftops, and... a junkyard" over the next shot
		l2 = C.say_async("intro_02")
		await C.wait(3.0)
	else:
		await C.say("cs_intro_city", 0.6)
	# 3. over the gardens and out to the junkyard
	if cine:
		# 3a: the rooftop gardens from above, drifting out; 3b: low over the scrap towards the porch (hand-off to the gear)
		var rest: float = maxf(0.0, l2 - 3.0) + 0.5
		C.cut(S.at(Vector3(-66, 24, 34)), S.at(Vector3(-10, 3, 44)), 50.0)
		C.move(S.at(Vector3(-48, 17, 50)), S.at(Vector3(-8, 3, 52)), 3.4, 46.0)
		await C.wait(3.2)
		C.cut(S.at(Vector3(-32, 8.5, 80)), S.at(Vector3(-6, 3.0, 88)), 44.0)
		C.move(S.at(Vector3(-13, 6.0, 91)), S.at(Vector3(1, 1.8, 94)), maxf(2.5, rest - 3.2), 36.0, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
		await C.wait(maxf(0.5, rest - 3.2))
	else:
		C.cut(S.at(Vector3(-66, 24, 34)), S.at(Vector3(-10, 3, 44)), 50.0)
		C.move(S.at(Vector3(-30, 12, 70)), S.at(Vector3(-2, 1.5, 86)), 7.0 if i37 else 9.5)
		if i37: await C.wait(maxf(0.0, l2 - 3.0) + 0.5)
		else: await C.say("intro_02", 1.0)
	# 4. the porch: start on the brass gear on the workbench (shallow focus), drift over to Vesk
	C.cut(bench + Vector3(-0.35, 0.3, -1.1), bench + Vector3(0, 0.02, 0), 34.0)
	C.focus(1.0)
	C.sway = 0.5
	if cine:
		# insert on the gear (a slow push), then the establishing wide: the porch, the chair, the bench, the yard
		C.rig(0.6, 1.0, 0.8)
		C.move(bench + Vector3(-0.3, 0.26, -0.9), bench + Vector3(0, 0.02, 0), 2.4)
		await C.wait(2.0)
		# the establishing wide (a slow push), then a medium of Vesk, then the porch from the other side
		C.cut(chair_pos + Vector3(5.5, 2.0, -9.0), seat + Vector3(1.2, 0.7, 0), 38.0)
		C.move(chair_pos + Vector3(3.6, 1.6, -6.8), seat + Vector3(1.0, 0.8, 0), 4.2, 34.0)
		C.focus(0.0); C.rig()
		var l3: float = C.say_async("intro_03")
		await C.wait(4.2)
		C.cut(_h(seat + Vector3(-1.3, 1.25, -3.4), seat + Vector3(0.1, 0.95, 0)), seat + Vector3(0.1, 0.95, 0), 34.0)
		C.move(_h(seat + Vector3(-1.0, 1.2, -3.0), seat + Vector3(0.1, 0.95, 0)), seat + Vector3(0.1, 0.95, 0), 3.4)
		C.focus(0.35); C.rig(1.0, 1.0, 1.2)
		await C.wait(3.4)
		C.cut(chair_pos + Vector3(-3.5, 0.9, -5.5), seat + Vector3(1.4, 1.0, 0), 40.0)
		C.move(chair_pos + Vector3(-2.8, 1.0, -5.3), seat + Vector3(1.2, 1.0, 0), 3.0)
		C.focus(0.0); C.rig()
		await C.wait(maxf(0.5, l3 + 0.4 - 7.6))
	else:
		C.move(_h(seat + Vector3(1.6, 1.15, -3.4), seat + Vector3(0, 0.85, 0)), seat + Vector3(0, 0.85, 0), 8.0, 40.0)
		C.tw(C, "dof", 0.35, 3.0, 2.0)
		await C.wait(0.6 if i37 else 1.4)
		await C.say("intro_03", 0.6 if i37 else 1.4)
	# 5. "Finally. Nothing left to fix." A long sip.
	C.cut(_h(seat + Vector3(0.55, 1.0, -1.55), seat + Vector3(0, 0.95, 0.1)), seat + Vector3(0, 0.95, 0.1), 38.0)
	C.focus(0.8)
	if cine: C.rig(1.0, 1.0, 1.3)
	C.move(_h(seat + Vector3(0.45, 1.0, -1.3), seat + Vector3(0, 0.95, 0.1)), seat + Vector3(0, 0.95, 0.1), 5.0 if i37 else 9.0)
	vesk.look_point = chair_pos + Vector3(3, 1.6, -8)
	vesk.expression = "smug"
	await C.say("intro_04", 0.7 if i37 else 0.8)
	if not i37: await C.say("cs_intro_sip", 1.0)
	# 6. Dodger swoops in from the yard
	C.cut(_h(seat + Vector3(3.2, 1.4, -4.6), seat + Vector3(0.8, 0.9, 0)), seat + Vector3(0.8, 0.9, 0), 46.0)
	C.focus(0.0)
	C.setv(dodger, "global_position", chair_pos + Vector3(-9, 5, -14))
	C.tw(dodger, "global_position", chair_pos + Vector3(4, 3.0, -6), 1.2, 0.0, Tween.TRANS_SINE, Tween.EASE_OUT)
	C.tw(dodger, "global_position", seat + Vector3(1.25, 1.55, -0.3), 1.1, 1.2, Tween.TRANS_BACK, Tween.EASE_OUT)
	C.tw(dodger, "rotation:y", PI + 0.6, 0.8, 1.2)
	C.fx(func(): Snd.play("cutscenes_whoosh", -6); Snd.at("dash", dodger.global_position, -8))
	await C.wait(1.8 if i37 else 2.4)
	dodger.look_target = vesk
	dodger.act("spin")
	if i37:
		# intro37: Dodger arrives WITH the customer at the gate (his scrap-pile line and Vesk's "day off" play in the game)
		if cine:
			# Dodger's single, over Vesk's shoulder: he's all business
			# Dodger's single from Vesk's side, low, Vesk's shoulder at the frame edge
			var dpos: Vector3 = dodger.global_position
			var tv: Vector3 = (seat - dpos); tv.y = 0.0; tv = tv.normalized()
			var rv: Vector3 = tv.cross(Vector3.UP)
			if HeroPick.dome(): C.cut(dpos + tv * 1.1 + rv * 2.3 + Vector3(0, -0.15, 0), dpos, 38.0)   # wider angle: the dome hero's arm filled the old one
			else: C.cut(dpos + tv * 1.5 + rv * 1.5 + Vector3(0, -0.3, 0), dpos, 38.0)
			C.focus(0.7)
		await C.say("cs_intro_gate_1", 0.25)
		C.cut(_h(seat + Vector3(-0.6, 1.05, -1.6), seat + Vector3(0.3, 1.0, 0)), seat + Vector3(0.3, 1.0, 0), 40.0)   # he doesn't even look
		C.focus(0.8)
		C.auto_look = false
		vesk.look_point = chair_pos + Vector3(2, 1.4, -8)
		vesk.expression = "deadpan"
		vesk.gesture("cs_sit_no", 0.3, "cs_sit_drink")   # act43: "Sign says closed": a lazy finger wag, no
		await C.say("cs_intro_gate_2", 0.35)
		if cine:
			# the reverse: Dodger leans in (the squint), then the two-shot for the last word
			# low angle on Vesk with Dodger looming in over him
			var dp2: Vector3 = dodger.global_position
			# (camera on the side away from Dodger so his body never sits in the lens; Vesk's face stays clear)
			C.cut(_h(seat + Vector3(-1.5, 0.75, -1.6), (seat + Vector3(0, 1.1, 0)).lerp(dp2, 0.25)), (seat + Vector3(0, 1.1, 0)).lerp(dp2, 0.25), 40.0)
			C.focus(0.6)
			dodger.act("squint")
			vesk.play("cs_sit", 0.4)   # the mug comes down: he is finally listening, and his face reads
			await C.say("cs_intro_gate_3", 0.3)
			C.cut(_h(seat + Vector3(2.6, 1.7, -2.6), seat + Vector3(0.6, 1.2, 0)), seat + Vector3(0.6, 1.2, 0), 44.0)
			C.move(_h(seat + Vector3(2.3, 1.6, -2.3), seat + Vector3(0.6, 1.2, 0)), seat + Vector3(0.6, 1.2, 0), 4.0)
			C.focus(0.4)
			vesk.expression = "smug"
			vesk.gesture("cs_sit_drink", 0.3, "cs_sit")   # act43: "[sips loudly] Same thing."
			await C.say("cs_intro_gate_4", 0.8)
		else:
			C.cut(_h(seat + Vector3(2.6, 1.7, -2.6), seat + Vector3(0.6, 1.2, 0)), seat + Vector3(0.6, 1.2, 0), 44.0)
			C.move(_h(seat + Vector3(2.2, 1.6, -2.2), seat + Vector3(0.6, 1.2, 0)), seat + Vector3(0.6, 1.2, 0), 6.0)
			C.focus(0.5)
			dodger.act("squint")
			await C.say("cs_intro_gate_3", 0.3)
			vesk.expression = "smug"
			await C.say("cs_intro_gate_4", 0.8)
	else:
		await C.say("intro_05", 0.5)
		# 7. "Dodger. It's my day off." (he doesn't even look)
		C.cut(_h(seat + Vector3(-0.6, 1.05, -1.6), seat + Vector3(0.3, 1.0, 0)), seat + Vector3(0.3, 1.0, 0), 40.0)
		C.focus(0.8)
		C.auto_look = false
		vesk.look_point = chair_pos + Vector3(2, 1.4, -8)
		vesk.expression = "annoyed"
		await C.say("intro_06", 1.2)
		# 8. the customer at the gate
		C.cut(_h(seat + Vector3(2.6, 1.7, -2.6), seat + Vector3(0.6, 1.2, 0)), seat + Vector3(0.6, 1.2, 0), 44.0)
		C.move(_h(seat + Vector3(2.2, 1.6, -2.2), seat + Vector3(0.6, 1.2, 0)), seat + Vector3(0.6, 1.2, 0), 10.0)
		C.focus(0.5)
		dodger.act("hop")
		await C.say("cs_intro_gate_1", 0.3)
		vesk.expression = "deadpan"
		await C.say("cs_intro_gate_2", 0.3)
		dodger.act("squint")
		await C.say("cs_intro_gate_3", 0.3)
		vesk.expression = "smug"
		await C.say("cs_intro_gate_4", 1.2)
	C.auto_look = true
	# 9. 7:59:57 ... 8:00:00, the relay dish on the Signal Mast pulses, a voice on the wind
	C.cut(_h(seat + Vector3(2.4, 1.3, -3.6), seat + Vector3(0.5, 0.9, 0)), seat + Vector3(0.5, 0.9, 0), 46.0)
	C.focus(0.0)
	C.clock_label.text = "SKYHARBOR   7:59:57 AM"
	C.tw(C, "clock_a", 1.0, 0.6)
	if cine: C.move(_h(seat + Vector3(2.1, 1.25, -3.2), seat + Vector3(0.5, 0.9, 0)), seat + Vector3(0.5, 0.9, 0), 3.0)
	for s in ["58", "59"]:
		await C.wait(1.0)
		C.clock_label.text = "SKYHARBOR   7:59:%s AM" % s
		if cine and s == "58":
			# cut in on Vesk, mug stilled, as the last second ticks
			C.cut(_h(seat + Vector3(0.5, 1.05, -1.4), seat + Vector3(0, 1.0, 0.1)), seat + Vector3(0, 1.0, 0.1), 40.0)
			C.focus(0.8); C.rig(1.0, 1.0, 1.3)
	await C.wait(1.0)
	C.clock_label.text = "SKYHARBOR   8:00:00 AM"
	C.fx(func(): Snd.play("cutscenes_factory_whistle", -2, 0.0); Snd.play("checkpoint", -6))
	if cine:
		# the look: both heads snap round to the whistle, from behind them, the city beyond. Then the reveal.
		vesk.look_point = mast; dodger.look_target = null
		C.tw(dodger, "rotation:y", C.face_to(dodger, mast), 0.3)
		var mid: Vector3 = (seat + dodger.global_position) * 0.5
		var away: Vector3 = (mid - mast); away.y = 0.0; away = away.normalized()
		# from out in the yard: both look past the camera, towards the mast
		C.cut(mid - away * 3.4 + Vector3(0, 0.2, 0), mid + Vector3(0, 0.35, 0), 44.0)
		C.focus(0.0); C.rig(0.8, 1.0, 1.4)
		await C.wait(1.1)
	var mh := 6.0 if cine else 0.0   # (on the set the long lens rises over the plaza gate's banner)
	if cine:
		# the reveal, in four shots: long lens on the mast (rings start), a closer shot on the dish pulsing under
		# "Clock. In.", the two of them turning to look, and back to the long lens for the narrator
		var ringc := Color(1, 0.5, 0.15)
		var dp_node = Game.level.get("dish_pivot") if Game.level else null
		var dish: Vector3 = ((dp_node as Node3D).global_position if dp_node is Node3D else mast + Vector3(0, 3.0, 0)) + Vector3(9.0, -4.5, 0)
		var ringp: Vector3 = dish
		C.cut(S.at(Vector3(-3, 3.2 + mh, 73)), mast + Vector3(0, 0.5, 0), 16.0)
		C.move(S.at(Vector3(-2.8, 3.3 + mh, 72.5)), mast + Vector3(0, 0.9, 0), 3.0, 14.0)
		C.focus(0.0); C.rig(0.0, 0.0, 0.0)
		C.clear_view(2.0, 90.0)
		C.tw(C, "clock_a", 0.0, 1.0, 0.4)
		for i in 2:
			C.fx(func(): FX.ring(ringp, ringc, 3.0 + i))
			await C.wait(0.55)
		# close on the dish: rings pulse out under the voice
		var cl: float = C.say_async("cs_intro_clock")
		# (same lens position as the long lens, tighter: whatever stands in front of the dish stays out of the way)
		var lens0: Vector3 = S.at(Vector3(-3, 3.2 + mh, 73))
		C.cut(lens0, dish, 11.0)
		C.move(lens0 + Vector3(0.3, 0.1, -0.5), dish + Vector3(0, 0.2, 0), 3.0, 8.0)
		C.focus(0.0)
		C.clear_view(2.5, 90.0)
		for i in 3:
			C.fx(func(): FX.ring(ringp, ringc, 4.0 + i))
			await C.wait(0.7)
		await C.wait(maxf(0.0, cl - 2.1) + 0.4)
		# the two of them, turning to the mast
		vesk.look_point = mast
		dodger.look_target = null
		C.tw(dodger, "rotation:y", C.face_to(dodger, mast), 0.6)
		var mid2: Vector3 = (seat + dodger.global_position) * 0.5
		var away2: Vector3 = (mid2 - mast); away2.y = 0.0; away2 = away2.normalized()
		C.cut(mid2 - away2 * 2.6 + Vector3(0, 0.5, 0), mid2 + Vector3(0, 0.45, 0), 40.0)
		C.move(mid2 - away2 * 2.2 + Vector3(0, 0.5, 0), mid2 + Vector3(0, 0.5, 0), 3.0)
		C.focus(0.3); C.rig(0.8, 1.0, 1.4)
		var l7: float = C.say_async("intro_07")
		await C.wait(3.0)
		# back to the long lens, pushing in, rings still going
		C.cut(S.at(Vector3(-3, 3.2 + mh, 73)), mast + Vector3(3.0, 0.9, 0), 18.0)
		C.move(S.at(Vector3(-2.6, 3.3 + mh, 72.5)), mast + Vector3(2.0, 1.3, 0), maxf(2.0, l7 - 3.0), 11.0)
		C.focus(0.0); C.rig(0.0, 0.0, 0.0)
		C.clear_view(2.0, 90.0)
		for i in 3:
			C.fx(func(): FX.ring(ringp, ringc, 6.0 + i))
			await C.wait(1.1)
		await C.wait(maxf(0.0, l7 - 6.3) + 0.4)
		C.rig()
	else:
		C.cut(S.at(Vector3(-3, 3.2 + mh, 73)), mast + Vector3(0, 0.5, 0), 16.0)
		C.move(S.at(Vector3(-2.6, 3.4 + mh, 72)), mast + Vector3(0, 1.2, 0), 7.0, 11.0)
		C.clear_view(2.0, 90.0)   # (on the set: nothing in the way of the long lens)
		C.tw(C, "clock_a", 0.0, 1.0, 1.2)
		for i in (2 if i37 else 4):
			C.fx(func(): FX.ring(mast + Vector3(0, 1.5, 0), Color(1, 0.5, 0.15), 3.0 + i))
			await C.wait(0.45 if i37 else 0.5)
		var cl: float = C.say_async("cs_intro_clock")
		if i37:
			# the last two rings pulse under "Clock. In."
			for i in 2:
				C.fx(func(): FX.ring(mast + Vector3(0, 1.5, 0), Color(1, 0.5, 0.15), 5.0 + i))
				await C.wait(0.5)
			await C.wait(maxf(0.0, cl - 1.0) + 0.3)
		else:
			await C.wait(cl + 0.4)
		vesk.look_point = mast
		dodger.look_target = null
		C.tw(dodger, "rotation:y", C.face_to(dodger, mast), 0.6)
		await C.say("intro_07", 0.4 if i37 else 0.6)
	# 10. the coffee maker clocks in
	var cm_eye: StandardMaterial3D = coffee.get_meta("eye")
	var card: Node3D = coffee.find_child("Card", true, false)
	var stamp: Node3D = coffee.find_child("Stamp", true, false)
	var hat: Node3D = coffee.find_child("Hat", true, false)
	var cpos := coffee.global_position
	C.cut(cpos + Vector3(-0.55, 0.42, -0.95), cpos + Vector3(0, 0.25, 0), 34.0)
	C.focus(1.0)
	await C.wait(0.4 if i37 else 0.8)
	cm_eye.emission = Color(1, 0.3, 0.1)
	C.fx(func(): Snd.at("ui_select", cpos, -4))
	C.tw(card, "position:y", 0.52, 0.25, 0.0, Tween.TRANS_BACK, Tween.EASE_OUT)
	await C.wait(0.6)
	C.tw(stamp, "position:y", 0.39, 0.08, 0.0, Tween.TRANS_EXPO, Tween.EASE_IN)
	await C.wait(0.1)
	C.fx(func(): Snd.at("melee_hit", cpos, -6); FX.sparks(cpos + Vector3(0, 0.45, 0), Color(1, 0.8, 0.4), 6, 2.0))
	C.tw(stamp, "position:y", 0.46, 0.2, 0.05)
	C.tw(card, "position:y", 0.33, 0.3, 0.4)
	await C.wait(0.5)
	C.tw(hat, "scale", Vector3.ONE, 0.3, 0.0, Tween.TRANS_BACK, Tween.EASE_OUT)
	C.tw(hat, "position:y", 0.45, 0.3, 0.0, Tween.TRANS_BACK, Tween.EASE_OUT)
	C.fx(func(): Snd.at("cell_pickup", cpos, -8))
	await C.wait(0.6)
	vesk.look_target = coffee; dodger.look_target = coffee
	dodger.act("shock")
	vesk.expression = "surprised"
	await C.say("sky_intro_coffee_1", 0.3)
	C.cut(_h(seat + Vector3(0.5, 1.05, -1.45), seat + Vector3(0, 1.0, 0.1)), seat + Vector3(0, 1.0, 0.1), 38.0)
	C.focus(0.8)
	if cine: vesk.play("cs_sit", 0.3)   # mug down in his lap: the face is clear for the line
	vesk.expression = "annoyed"
	vesk.gesture("cs_sit_no", 0.25, "cs_sit")   # act43: "No. I'm retired." (insisting, finger wag)
	await C.say("sky_intro_coffee_2", 0.3 if i37 else 0.4)
	C.cut(cpos + Vector3(-0.35, 0.32, -0.6), cpos + Vector3(0, 0.38, 0), 30.0)
	C.focus(1.0)
	await C.say("sky_intro_coffee_3", 0.4 if i37 else 0.6)
	# 11. the toaster growls
	var tpos := toaster.global_position
	var t_eye: StandardMaterial3D = toaster.get_meta("eye")
	C.cut(tpos + Vector3(0.5, 0.35, -0.8), tpos + Vector3(0, 0.12, 0), 34.0)
	C.tw(t_eye, "emission_energy_multiplier", 4.0, 0.5)
	for i in 6:
		C.tw(toaster, "rotation:z", 0.08 if i % 2 == 0 else -0.08, 0.08)
		await C.wait(0.1)
	C.setv(toaster, "rotation:z", 0.0)
	C.fx(func(): Snd.at("roller_fuse", tpos, -8))
	await C.say("intro_08", 0.4)
	var toast: Node3D = toaster.find_child("Toast", true, false)
	C.tw(toast, "position:y", 0.35, 0.25, 0.0, Tween.TRANS_QUAD, Tween.EASE_OUT)
	C.tw(toast, "position:y", 0.0, 0.3, 0.3, Tween.TRANS_QUAD, Tween.EASE_IN)
	await C.wait(0.6 if i37 else 0.8)
	C.focus(0.0)
	# 12. montage: all over town, bots put on hard hats. The dock worker...
	C.cut(dock_bot.global_position + Vector3(2.2, 1.4, 3.0), dock_bot.global_position + Vector3(0, 0.8, 0), 40.0)
	C.move(dock_bot.global_position + Vector3(1.6, 1.2, 2.2), dock_bot.global_position + Vector3(0, 0.9, 0), 2.6, 34.0)
	await C.wait(0.5)
	if not hats.is_empty(): C.tw(hats[0], "scale", Vector3.ONE, 0.25, 0.0, Tween.TRANS_BACK, Tween.EASE_OUT)
	C.fx(func(): Snd.at("cell_pickup", dock_bot.global_position, -6); FX.sparks(dock_bot.global_position + Vector3(0, 1, 0), Color(1, 0.8, 0.3), 6, 2.0))
	C.tw(dock_bot, "rotation:y", dock_bot.rotation.y + PI, 0.5, 0.4, Tween.TRANS_BACK, Tween.EASE_OUT)
	if cine:
		# it drops its crate run and rolls off on a new heading, all business
		C.setv(dock_bot, "global_position", dock_bot.global_position)   # (cancels its crate run from the docks shot)
		C.tw(dock_bot, "global_position", dock_bot.global_position + Vector3(-3, 0, 2.5), 1.6, 0.6, Tween.TRANS_QUAD, Tween.EASE_IN)
		await C.wait(1.6)
	else:
		await C.wait(1.2 if i37 else 1.4)
	# ...and the mail hornet over the plaza
	var mp: Vector3 = mail_bot.global_position
	C.cut(mp + Vector3(-2.5, 0.2, 3.5), mp, 40.0)
	if cine: C.move(mp + Vector3(-1.8, 0.6, 3.0), mp + Vector3(-1, 0.2, 0), 4.0, 34.0)
	C.tw(mail_bot, "global_position", mp + Vector3(-2, 0.4, -1), 3.5, 0.0, Tween.TRANS_SINE)
	C.look_node = mail_bot
	await C.wait(0.4)
	C.fx(func(): Snd.at("cell_pickup", mp, -6))
	if cine:
		# the mail hornet wheels round and buzzes off to work (Dodger's hard-hat line went with the hats)
		await C.wait(2.4)
	else:
		C.tw(hats[1], "scale", Vector3.ONE, 0.25, 0.0, Tween.TRANS_BACK, Tween.EASE_OUT)
		await C.say("cs_intro_mail", 0.2)
	C.look_node = null
	# ...and one bot that does NOT clock in: Gizmart, at his plaza kiosk
	var giz := _gizmart_spot() if not i37 else []   # intro37: Gizmart says these to Vesk's face at his kiosk
	if giz.size() > 0:
		var gp: Vector3 = giz[0]; var gf: Vector3 = giz[1]
		var gside := gf.cross(Vector3.UP)
		C.cut(gp + gf * 3.6 + gside * 1.2 + Vector3(0, 1.5, 0), gp + Vector3(0, 1.5, 0), 40.0)
		C.move(gp + gf * 2.8 + gside * 0.8 + Vector3(0, 1.5, 0), gp + Vector3(0, 1.6, 0), 9.0, 36.0)
		C.fx(func(): Snd.at("gizmart_chime", gp, -2))
		await C.say("cs_intro_gizmart", 0.2)
		await C.say("cs_intro_gizmart_2", 0.4)
	# 13. every bot goes haywire: rollers in the yard, a hornet over the wall, sparks from the generator
	var gen := S.at(Vector3(10, 1.4, 94.5))
	if cine:
		C.cut(S.at(Vector3(3, 5.5, 98.5)), S.at(Vector3(-3, 0.5, 79)), 52.0)
		C.move(S.at(Vector3(2, 6.0, 99.0)), S.at(Vector3(-3.5, 0.5, 78)), 2.2, 48.0)
	else:
		C.cut(S.at(Vector3(3, 5.5, 98.5)), S.at(Vector3(-3, 0.5, 79)), 52.0)
		C.move(S.at(Vector3(1, 6.5, 99.5)), S.at(Vector3(-4, 0.5, 77)), 7.0)
	if not hats.is_empty(): C.tw(hats[2], "scale", Vector3.ONE, 0.2)
	C.tw(roller, "global_position", S.at(Vector3(-6, 0, 80)), 5.0, 0.0, Tween.TRANS_LINEAR)
	C.tw(roller, "rotation:y", 2.4, 5.0)
	C.tw(roller2, "global_position", S.at(Vector3(4, 0, 79)), 4.0, 0.3, Tween.TRANS_LINEAR)
	C.tw(hornet, "global_position", S.at(Vector3(12, 5, 74)), 6.0, 0.0, Tween.TRANS_LINEAR)
	C.fx(func(): FX.sparks(gen, Color(1, 0.7, 0.3), 16, 5.0); Snd.at("bot_spawn", S.at(Vector3(-6, 0, 80)), -4))
	await C.wait(0.3 if i37 else 0.5)
	var l9: float = C.say_async("intro_09")
	if cine:
		await C.wait(1.9)
		# low and close: the hard-hatted roller barrelling through the yard
		C.cut(S.at(Vector3(-2.5, 0.9, 85.5)), S.at(Vector3(-8, 1.0, 80.5)), 38.0)
		C.look_node = roller; C.look_off = Vector3(0, 0.9, 0)
		C.move(S.at(Vector3(-1.5, 1.1, 85.0)), S.at(Vector3(-8, 1.0, 80.5)), 1.4, 34.0)
		C.focus(0.6); C.rig(1.0, 1.0, 1.2)
		await C.wait(1.4)
		# the generator spits sparks
		C.look_node = null; C.look_off = Vector3.ZERO
		C.cut(gen + Vector3(-2.2, 0.9, 3.0), gen + Vector3(0, 0.2, 0), 36.0)
		C.focus(0.5, 3.8); C.rig(0.0, 0.0, 0.0)
		C.fx(func(): FX.sparks(gen, Color(1, 0.7, 0.3), 12, 4.0); Snd.at("explode_small", gen, -10))
		await C.wait(0.5)
		C.fx(func(): FX.sparks(gen, Color(1, 0.7, 0.3), 10, 4.0))
		await C.wait(maxf(0.3, l9 - 3.8 + 0.3))
		C.focus(0.0); C.rig()
	else:
		await C.wait(l9 + (0.3 if i37 else 0.5))
		C.fx(func(): FX.sparks(gen, Color(1, 0.7, 0.3), 10, 4.0))
	if cine:
		# reaction insert: Vesk, mug halfway to his mouth, watching it all go wrong
		vesk.look_target = roller
		vesk.play("cs_sit", 0.3)
		C.cut(_h(seat + Vector3(0.7, 1.0, -1.4), seat + Vector3(-0.25, 1.0, 0.1)), seat + Vector3(-0.25, 1.0, 0.1), 36.0)
		C.focus(0.9); C.rig(1.0, 0.8, 1.5)
		await C.wait(1.3)
		C.focus(0.0); C.rig()
	# 14. Dodger picks up the signal, looking north to the mast
	if cine:
		# over Dodger's shoulder, looking out to the mast, the yard banner struck from the sightline
		var dg: Vector3 = dodger.global_position
		C.cut(dg + Vector3(1.5, 0.25, 2.6), dg + Vector3(-1.3, 0.55, -6.0), 36.0)
		C.clear_view(3.0, 90.0)
	else:
		C.cut(dodger.global_position + Vector3(0.5, 0.35, 1.4), mast, 30.0)
	C.tw(dodger, "rotation:y", PI, 0.6)
	dodger.look_target = null
	dodger.act("hop")
	await C.say("intro_10", 0.3 if i37 else 0.4)
	# 15. "Somebody else's problem." (back to the coffee)
	C.cut(_h(seat + Vector3(0.5, 1.05, -1.45), seat + Vector3(0, 1.0, 0.1)), seat + Vector3(0, 1.0, 0.1), 38.0)
	C.focus(0.8)
	vesk.look_target = null; vesk.look_point = chair_pos + Vector3(2, 1.2, -8)
	vesk.expression = "deadpan"
	vesk.gesture("cs_sit_answer", 0.3, "cs_sit")   # act43: "Somebody else's problem." (dismissive hands)
	await C.say("intro_11", 0.4 if i37 else 0.6)
	# 16. a roller (in a hard hat) trundles up the porch steps and eats the chair
	C.cut(chair_pos + Vector3(4.0, 1.7, -4.2), chair_pos + Vector3(-0.3, 0.6, 0), 46.0)
	C.focus(0.0)
	C.setv(roller, "global_position", chair_pos + Vector3(-5, porch_y - 0.4, -4))
	C.tw(roller, "global_position", chair_pos + Vector3(-1.4, porch_y, -0.9), 1.6, 0.0, Tween.TRANS_LINEAR)
	C.tw(roller, "rotation:y", 0.9, 1.6)
	C.fx(func(): Snd.at("roller_roll", chair_pos, -2))
	await C.wait(1.0)
	# Vesk hops out of the chair
	vesk.look_target = roller
	vesk.anticipate(0.3, 1.0)   # act43: lean and coil before the hop
	await C.wait(0.3)
	vesk.play("jump", 0.1)
	C.tw(vesk, "sit", 0.0, 0.3); C.tw(vesk, "slump", 0.0, 0.3)
	C.tw(vesk, "global_position", chair_pos + Vector3(1.6, porch_y - 0.4 + 0.02, -0.9), 0.55, 0.0, Tween.TRANS_QUAD, Tween.EASE_OUT)
	await C.wait(0.55)
	vesk.play("land", 0.05)
	C.fx(func(): Snd.at("land", vesk.global_position, -4))
	await C.wait(0.35)
	vesk.play("idle", 0.3)
	C.setv(vesk, "rotation:y", C.face_to(vesk, chair_pos))
	if cine:
		await _chomp_chair(roller, chair, chair_pos, porch_y)
		vesk.gesture("cs_startle", 0.12, "idle")   # act43: flinches back as the chair goes
		await C.wait(0.35)
	else:
		C.tw(roller, "global_position", chair_pos + Vector3(-0.2, porch_y, -0.3), 0.5)
		await C.wait(0.5)
		C.fx(func(): Snd.at("crate_break", chair_pos, -2); FX.puff(chair_pos + Vector3(0, 0.6, 0), Color(0.6, 0.5, 0.4)); FX.shake(0.3))
		vesk.gesture("cs_startle", 0.12, "idle")   # act43: flinches back as the chair goes
		if chair:
			C.tw(chair, "rotation:z", 1.45, 0.35, 0.0, Tween.TRANS_BOUNCE, Tween.EASE_OUT)
			C.tw(chair, "position", chair.position + Vector3(0.35, -0.05, -0.2), 0.35)
			C.tw(chair, "scale", Vector3(1, 0.75, 1), 0.3)
		await C.wait(0.45 if i37 else 0.6)
	dodger.look_target = vesk
	await C.say("intro_12", 0.4)
	# 17. "...That was a good chair." Then the long-suffering decision.
	if cine: C.cut(_h(vesk.global_position + Vector3(-1.5, 1.3, -0.7), vesk.global_position + Vector3(0, 1.3 + _dl, 0)), vesk.global_position + Vector3(0, 1.3 + _dl, 0), 32.0)   # front 3/4 on his face
	else: C.cut(_h(vesk.global_position + Vector3(0.9, 1.25, -1.5), vesk.global_position + Vector3(0, 1.3 + _dl, 0)), vesk.global_position + Vector3(0, 1.3 + _dl, 0), 36.0)
	C.focus(1.0)
	vesk.look_target = null; vesk.look_point = chair_pos
	vesk.expression = "surprised"
	await C.wait(0.4)
	await C.say("cs_intro_chair", 0.5)
	vesk.expression = "angry"
	var fp: float = vesk.gesture("cs_facepalm", 0.25, "idle")
	await C.wait(minf(fp, 1.7 if i37 else 2.2) if fp > 0.0 else 0.6)
	C.cut(_h(vesk.global_position + Vector3(-1.2, 1.15, -1.6), vesk.global_position + Vector3(0, 1.0 + _dl, 0)), vesk.global_position + Vector3(0, 1.0 + _dl, 0), 40.0)
	C.setv(vesk, "rotation:y", C.face_to(vesk, vesk.global_position + Vector3(-1, 0, -2)))
	vesk.look_point = Vector3.INF
	vesk.look_target = dodger
	C.tw(roller, "global_position", S.at(Vector3(-8, 0.0, 79)), 2.4, 0.4, Tween.TRANS_QUAD, Tween.EASE_IN)
	vesk.gesture("cs_talk_angry", 0.3, "idle")   # act43: "Fine. Let's go unplug it." (through his teeth)
	await C.say("intro_13", 0.3)
	vesk.expression = "neutral"
	vesk.hold_mug(false)
	# 18. Dodger cheers, zooms off for the scrap pile... and crashes
	var dp: Vector3 = dodger.global_position
	C.cut(dp + Vector3(1.8, 0.4, 2.2), dp, 44.0)
	C.focus(0.6)
	dodger.look_target = null
	dodger.act("spin")
	C.tw(dodger, "rotation:y", C.face_to(dodger, crash), 0.4)
	await C.say("intro_14", 0.1)
	C.focus(0.0)
	var fly: float = C.line_len("sky_intro_crash_1")
	if not C.ffwd(): Snd.voice("sky_intro_crash_1", true)
	C.cut(S.at(Vector3(1.5, 2.6, 93.5)), dp, 46.0)
	C.look_node = dodger
	C.tw(dodger, "global_position", dp + Vector3(-1, 2.5, -3), 0.7, 0.0, Tween.TRANS_SINE, Tween.EASE_OUT)
	C.tw(dodger, "global_position", crash + Vector3(0.4, 1.8, 2.5), fly * 0.55, 0.7, Tween.TRANS_SINE, Tween.EASE_IN_OUT)
	C.tw(dodger, "tilt", Vector3(0.4, 0, 0.3), 0.6, 0.7)
	C.tw(C, "cam_fov", 34.0, fly * 0.7)
	C.fx(func(): Snd.at("dash", dp, -4); Snd.play("cutscenes_whoosh", -8))
	await C.wait(0.7 + fly * 0.55)
	C.tw(dodger, "global_position", crash + Vector3(0, 0.25, 0), 0.25, 0.0, Tween.TRANS_QUAD, Tween.EASE_IN)
	await C.wait(0.25)
	C.fx(func(): Snd.at("explode_small", crash, -4); FX.sparks(crash + Vector3(0, 0.3, 0), Color(1, 0.7, 0.3), 18, 5.0); FX.puff(crash + Vector3(0, 0.4, 0), Color(0.5, 0.45, 0.4)); FX.shake(0.4))
	C.setv(dodger, "tilt", Vector3(0.9, 0.4, 1.2)); dodger.hover = 0.0; dodger.dim = 0.6
	await C.wait(maxf(0.4, fly * 0.45 - 0.25) + (0.6 if i37 else 1.0))
	# 19. hand over: Vesk on the porch steps, looking out at the yard
	C.look_node = null
	vesk.look_target = null
	C.setv(vesk, "global_position", start + Vector3(0, -0.1, 0.9))
	C.setv(vesk, "rotation:y", PI)
	vesk.play("idle")
	C.cut(start + Vector3(0.7, 2.0, 4.6), start + Vector3(0, 1.2, -3.0), 50.0)
	if cine: C.move(start + Vector3(0.3, 1.8, 3.7), start + Vector3(0, 1.2, -3.0), 1.6, 46.0)
	C.walk(vesk, start + Vector3(0, -0.1, 0), 2.0)
	await C.wait(0.6)
	vesk.play("idle", 0.3)
	await C.wait(0.4)
	if level_chair:  # the chewed chair stays knocked over
		level_chair.rotation.z = 1.45; level_chair.scale = Vector3(1, 0.75, 1)

## cine: the roller eats the chair in beats you can read. It rolls up and stops, rocks back (the wind-up), rams the
## chair (it shudders, splinters fly), backs off, rams again: the chair goes over and folds. A low insert sells the hit.
func _chomp_chair(roller: Node3D, chair: Node3D, chair_pos: Vector3, porch_y: float) -> void:
	var at := chair_pos + Vector3(-0.2, porch_y, -0.3)
	var from_dir: Vector3 = (roller.global_position - at); from_dir.y = 0.0
	from_dir = from_dir.normalized() if from_dir.length() > 0.01 else Vector3(-1, 0, -1).normalized()
	var stop := at + from_dir * 0.9
	C.tw(roller, "global_position", stop, 0.4, 0.0, Tween.TRANS_QUAD, Tween.EASE_OUT)
	await C.wait(0.45)
	# a low insert: the roller squares up to the chair
	# side-on to the roller's line, on the side away from the hero, so his legs don't fill the frame
	var mid_c := chair_pos.lerp(stop, 0.5)
	var side := from_dir.cross(Vector3.UP).normalized()
	var hero := _hero
	if hero and side.dot(hero.global_position - mid_c) > 0.0: side = -side
	C.cut(mid_c + side * 1.9 + from_dir * 0.3 + Vector3(0, 0.45, 0), mid_c + Vector3(0, 0.4, 0), 38.0)
	C.focus(0.7)
	for bite in 2:
		# wind-up: rock back, then ram
		C.tw(roller, "global_position", stop + from_dir * 0.35, 0.22, 0.0, Tween.TRANS_SINE, Tween.EASE_OUT)
		await C.wait(0.26)
		C.tw(roller, "global_position", at + from_dir * (0.35 if bite == 0 else 0.05), 0.12, 0.0, Tween.TRANS_QUAD, Tween.EASE_IN)
		await C.wait(0.12)
		var big := bite == 1
		C.fx(func():
			Snd.at("crate_break", chair_pos, -4 if not big else -1)
			FX.puff(chair_pos + Vector3(0, 0.5, 0), Color(0.6, 0.5, 0.4))
			FX.sparks(chair_pos + Vector3(0, 0.5, 0), Color(0.75, 0.55, 0.35), 10 if big else 5, 3.5)
			FX.shake(0.15 if not big else 0.35))
		if chair:
			if not big:
				var r0 := chair.rotation.z
				C.tw(chair, "rotation:z", r0 + 0.22, 0.06)
				C.tw(chair, "rotation:z", r0 - 0.08, 0.1, 0.06)
				C.tw(chair, "rotation:z", r0, 0.12, 0.16)
			else:
				C.tw(chair, "rotation:z", 1.45, 0.35, 0.0, Tween.TRANS_BOUNCE, Tween.EASE_OUT)
				C.tw(chair, "position", chair.position + Vector3(0.35, -0.05, -0.2), 0.35)
				C.tw(chair, "scale", Vector3(1, 0.75, 1), 0.3)
		# bounce back off it
		C.tw(roller, "global_position", stop + from_dir * 0.1, 0.3, 0.05, Tween.TRANS_BACK, Tween.EASE_OUT)
		await C.wait(0.45 if not big else 0.6)
	C.focus(0.0)
	# back on the wide: it rocks on the spot, pleased with itself
	C.cut(chair_pos + Vector3(4.0, 1.7, -4.2), chair_pos + Vector3(-0.3, 0.6, 0), 46.0)
	for i in 3:
		C.tw(roller, "rotation:y", roller.rotation.y + (0.25 if i % 2 == 0 else -0.25), 0.12, i * 0.13)

## cine: keep the bench props on the workbench top (the toaster's old spot hung half off the front edge). The
## bench's top is found from its meshes; each prop is pulled in to sit 0.12 m inside the top's edges.
func _on_bench(a: Node3D, b: Node3D) -> void:
	var wb: Node3D = Game.level.find_child("workbench", false, false) if Game.level else null
	if wb == null: return
	var box := AABB()
	var first := true
	for m in wb.find_children("*", "VisualInstance3D", true, false):
		var ab: AABB = m.global_transform * (m as VisualInstance3D).get_aabb()
		box = ab if first else box.merge(ab)
		first = false
	if first: return
	for p in [a, b]:
		var n := p as Node3D
		var ab2 := AABB()
		var f2 := true
		for m in n.find_children("*", "VisualInstance3D", true, false):
			var q: AABB = m.global_transform * (m as VisualInstance3D).get_aabb()
			ab2 = q if f2 else ab2.merge(q)
			f2 = false
		var half := Vector2(ab2.size.x, ab2.size.z) * 0.5 if not f2 else Vector2(0.2, 0.2)
		var c := n.global_position
		var lo := Vector2(box.position.x, box.position.z) + half + Vector2(0.12, 0.12)
		var hi := Vector2(box.end.x, box.end.z) - half - Vector2(0.12, 0.12)
		c.x = clampf(c.x, lo.x, maxf(lo.x, hi.x)); c.z = clampf(c.z, lo.y, maxf(lo.y, hi.y))
		n.global_position = c

## The first Gizmart kiosk (position, front direction), from the Gizmart system or the level's shop spots.
func _gizmart_spot() -> Array:
	var g: Node = Game.main.get_node_or_null("Gizmart")
	if g and "kiosks" in g and g.kiosks.size() > 0 and is_instance_valid(g.kiosks[0].node):
		var k: Dictionary = g.kiosks[0]
		var pos: Vector3 = (k.node as Node3D).global_position
		var f: Vector3 = k.get("front", pos) - pos   # "front" is a point 1.5 m in front of the kiosk
		f.y = 0.0
		if f.length() > 0.01: return [pos, f.normalized()]
	var spots = Game.level.get("shop_spots") if Game.level else null
	if spots is Array and spots.size() > 0:
		var s: Dictionary = spots[0]
		var yaw: float = s.get("yaw", 0.0)
		return [s.pos, Vector3(sin(yaw), 0, cos(yaw))]
	return []

## Hero framing (2026-12-08): the shots above were framed for Vesk. The dome-suit hero is bigger (1.8 m tall,
## 1.8 m wide with the jets), so close and medium shots on him pull the camera back along the same line:
## tight shots most, wides not at all. Vesk (--hero-vesk) keeps the original framing.
const HeroPick := preload("res://scripts/hero_pick.gd")
var _hero: Node3D
var _dl := 0.18 if HeroPick.dome() else 0.0   # standing head is higher on the dome hero
func _h(cam: Vector3, look: Vector3) -> Vector3:
	if not HeroPick.dome(): return cam
	var d := cam.distance_to(look)
	var k := lerpf(1.8, 1.0, clampf((d - 1.5) / 4.5, 0.0, 1.0))
	return look + (cam - look) * k + Vector3(0, 0.12 * (k - 1.0) * 2.0, 0)
