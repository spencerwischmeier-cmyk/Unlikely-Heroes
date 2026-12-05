extends RefCounted
## THE HAUL (story30): a short skippable beat on the Roof Gardens promenade, after the gardens are cleared and
## before the Signal Mast (systems/story_beats.gd beat "haul", level/areas/y_story30.gd). Vesk, heading for the
## mast hooks, stops at the rail: down on the Freight Approach a neat line of hard-hatted work crews rolls north
## toward the Crane Yard, each carrying a piece of Skyharbor over its head (a bench, a lamp post, the Rusty
## Kettle's sign, a street clock, a planter).
##   Dodger: "They're not wrecking the city. They're packing it."
##   Vesk:   "Nobody takes a city apart for fun. Somebody's building something."
##   Dodger: "With OUR benches?"
## It answers nothing: it only says the bots are working for someone and taking the city somewhere. (Where it
## goes turns up in the Crane Yard after the broadcast: the OUTBOUND pile, y_story30.gd.)
## About 14 s. Staged from level data (the promenade and yard_approach islands; fixed fallbacks).
## Review alone: `-- --cut=haul --no-bots` (`--cut-t=<s>`, `--cut-stills=<dir>`). Off: `--no-cut-haul` (the beat's
## lines then play in-game) or `--no-beat-haul` / `--no-story30` (no beat at all).

const Props := preload("res://scripts/cutscene/props.gd")
const P32 := preload("res://scripts/polish32.gd")
const A35 := preload("res://scripts/audio35.gd")   # audio35: the crews' trundle and their loads (`--no-audio35`: as before)
const KINDS := ["bench", "lamp", "sign", "clock", "planter"]
var C: Node
var haulers: Array = []
var trundle: AudioStreamPlayer3D = null

func run() -> void:
	var U := Vector3.UP
	# Vesk at the promenade's east rail, two thirds of the way to the hooks; the crews on the Freight Approach
	var pr: Rect2 = C.island_rect("promenade", Rect2(-56, -40, 6, 26))
	var py: float = C.island_center("promenade", Vector3(0, 8.8, 0)).y
	var stand := Vector3(pr.end.x - 1.1, py, pr.position.y + pr.size.y * 0.40)
	# polish32 (`--no-polish32-haul`): that spot was 0.7 m from a promenade lamp pole, which then stood between
	# the camera and Vesk in the close shots; he stops 2.6 m further south along the rail, clear of it
	if P32.on("haul"): stand.z += 2.6
	var ap: Rect2 = C.island_rect("yard_approach", Rect2(-14, -6, 8, 15))
	var lane_x := ap.get_center().x
	var lane_a := Vector3(lane_x, 0.0, ap.end.y + 4.0)      # south end (toward the plaza)
	var lane_b := Vector3(lane_x, 0.0, ap.position.y - 26.0)  # north, on toward the yard
	var mid := Vector3(lane_x, 0.6, (lane_a.z + lane_b.z) * 0.5 + 6.0)
	var look := Vector3(mid.x - stand.x, 0, mid.z - stand.z).normalized()
	var side := look.cross(U).normalized()
	var head := stand + U * 1.45
	if C.start_args.has("cut-log"): print("[haul] stand %s lane %s -> %s" % [stand, lane_a, lane_b])

	var vesk: Node3D = C.make_vesk(stand, atan2(look.x, look.z))
	var dpos := stand - side * 1.0 + U * 1.9 - look * 0.2
	var dodger: Node3D = C.make_dodger(dpos, atan2(look.x, look.z))
	vesk.look_point = mid; dodger.look_target = null
	# the crews: one file, 3.2 m apart, rolling north at a steady 2.2 m/s with a little bob
	var dir := (lane_b - lane_a).normalized()
	for i in KINDS.size():
		var h: Node3D = C.actor(Props.hauler(KINDS[i]), lane_a - dir * (i * 3.2), atan2(dir.x, dir.z))
		haulers.append(h)
		var dur := (lane_a.distance_to(lane_b) + i * 3.2) / 2.2
		C.tw(h, "global_position", lane_b, dur, 0.0, Tween.TRANS_LINEAR)
		var cargo: Node3D = h.get_node("Cargo")
		for k in 12: C.tw(cargo, "position:y", 1.25 + (0.08 if k % 2 == 0 else 0.0), 0.55, k * 0.55)
	Snd.loop("wind_loop", true, -12)
	# audio35: the file of crews trundles by (a loop riding on the middle hauler; the camera is 10-30 m off)
	if A35.has("a35_haul_trundle"): trundle = Snd.loop3("a35_haul_trundle", haulers[2], 4.0, 14.0, 80.0)

	# 1. over Vesk's shoulder at the rail: the line of crews down below, tiny, crossing the frame
	var ots := stand - look * 2.4 + side * 1.2 + U * 2.3
	C.cut(ots, head.lerp(mid, 0.3), 40.0)
	C.move(ots - look * 0.3 + U * 0.25, head.lerp(mid + dir * 4.0, 0.4), 5.0, 34.0)
	C.tw(C, "fade", 0.0, 0.8)
	await C.wait(2.0)
	# 2. long lens on the file going by: lamp post, the tea house sign, the clock
	var tele := stand + look * 0.3 + side * 0.4 + U * 3.4
	C.cut(tele, haulers[1].global_position + U * 1.0, 8.0)
	C.look_node = haulers[2]; C.look_off = U * 1.1
	if A35.has("a35_haul_load"): C.fx(func(): Snd.at("a35_haul_load", haulers[2].global_position + U * 1.3, 0, 0.05, 1.0))
	else: C.fx(func(): Snd.at("lift_move", mid, -10))
	var l1: float = C.say_async("s30_haul_1")
	await C.wait(maxf(3.2, l1 * 0.6))
	# 3. Dodger leans in beside Vesk's head (the crews over their shoulders)
	if P32.on("haul"): C.cut(head + side * 1.0 + look * 2.0 + U * 0.1, (head + dpos) * 0.5 + side * 0.15, 40.0)   # (clear of the hedge)
	else: C.cut(head + side * 1.6 + look * 1.7 + U * 0.3, (head + dpos) * 0.5, 38.0)
	dodger.look_target = vesk
	await C.wait(maxf(0.4, l1 * 0.4 + 0.3))
	# 4. Vesk, from out over the drop: he watches them go
	C.cut(head + look * 1.5 + side * 0.35 + U * 0.05, head, 30.0)
	C.focus(1.0)
	C.move(head + look * 1.3 + side * 0.3 + U * 0.05, head, 5.0, 28.0)
	vesk.look_point = Vector3.INF; vesk.look_target = haulers[KINDS.size() - 1]
	await C.wait(0.4)
	await C.say("s30_haul_2", 0.3)
	# 5. "With OUR benches?" Dodger to camera, then the last of the file rolls out of sight north
	C.focus(0.0)
	C.cut(dpos + look * 1.7 + side * 0.4 + U * 0.1, dpos, 34.0)
	dodger.look_target = null
	dodger.act("shock")
	await C.say("s30_haul_3", 0.4)
	var far := stand + side * 0.6 + U * 3.4
	C.cut(far, haulers[KINDS.size() - 3].global_position + U, 18.0)
	C.look_node = haulers[KINDS.size() - 3]; C.look_off = U * 1.0
	vesk.look_target = null; vesk.look_point = lane_b
	await C.wait(1.8)
	C.tw(C, "fade", 1.0, 0.5)
	await C.wait(0.55)

func cleanup() -> void:
	if is_instance_valid(trundle): trundle.queue_free()
	trundle = null
	haulers.clear()
