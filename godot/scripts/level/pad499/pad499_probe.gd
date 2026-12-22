extends "res://scripts/level/pad498/pad498_probe.gd"
## pad499 probe: when aim assist and the pad camera turn on and off as the player swaps between pad and mouse, with a
## stand-in bot 12 m ahead, just off the crosshair. `--pad499-probe=strength,aim` (run with --no-title --no-bots --no-cutscenes
## --no-capture --pad-style=ps --save=<own>), then quits.
const M266 := preload("res://scripts/level/mouse266/mouse266.gd")
class Stub extends Node3D:
	var dead := false
	func center() -> Vector3: return global_position
var bot: Stub

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; process_priority = 2000
	parts = ["strength", "aim"]
	for a in OS.get_cmdline_user_args(): if a.begins_with("--pad499-probe="): parts = Array(a.get_slice("=", 1).split(","))
	_run.call_deferred()

func say(s: String) -> void: print("[pad499] " + s)
func fire(on: bool) -> void:
	var e := InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = on; e.position = Vector2(300, 300); Input.parse_input_event(e)
func yaw() -> float: return rad_to_deg(Game.cam.yaw)

## everything let go, facing 6 deg left of the bot, device `d` in hand and at rest
func _start(d: int) -> void:
	fire(false); k(KEY_D, false); button(JOY_BUTTON_DPAD_DOWN, false); rest()
	await real(500)
	await place(); await to(d); await real(600)
	Game.cam._assist_prev = null
	bot.global_position = Game.cam.camera.global_position + Vector3(sin(0.1), 0.0, cos(0.1)) * 12.0
	Game.cam.yaw = 0.0; Game.cam.pitch = 0.0; await tick(2)
	bot.global_position = Game.cam.camera.global_position + Game.cam.aim_dir().rotated(Vector3.UP, 0.1) * 12.0

## degrees the view turns by itself in `n` ticks; `each` runs every tick
func _pull(n: int, each := Callable()) -> float:
	var y: float = Game.cam.yaw
	for i in n:
		if each.is_valid(): each.call(i)
		await tick()
	return rad_to_deg(angle_difference(y, Game.cam.yaw))

## [ms, frames, longest frame in ms] until using_pad is `want` (3000 ms = never)
func _until(want: bool) -> Array:
	var t0 := Time.get_ticks_msec(); var n := 0; var last := t0; var worst := 0
	while Game.player.using_pad != want and Time.get_ticks_msec() - t0 < 3000:
		await get_tree().process_frame; n += 1
		worst = maxi(worst, Time.get_ticks_msec() - last); last = Time.get_ticks_msec()
	return [Time.get_ticks_msec() - t0, n, worst]

## a slow mouse move as a big window sees it: 3 counts, 1 px of the game's own picture
func _fine(_i: int) -> void:
	var e := InputEventMouseMotion.new(); var x := 3.0
	e.relative = Vector2(x / 3.0, 0); e.screen_relative = Vector2(x, 0); e.position = Vector2(300, 300); Input.parse_input_event(e)

func _stub() -> void:
	if bot == null: bot = Stub.new(); get_parent().add_child(bot); bot.add_to_group("bots")

## the numbers to hold against --no-pad499 (run with --fixed-fps 60: the same ticks each time)
func _strength() -> void:
	_stub(); await tick(900)
	while Game.input_locked: await tick(30)
	await _start(1); axis(5, 1.0); await tick(6)
	say("STRENGTH pull while firing, 30 ticks: %.3f deg" % await _pull(30)); axis(5, 0.0)
	await _start(1); axis(2, 0.6)
	say("STRENGTH look stick at 0.6 over the bot, 20 ticks: %.3f deg" % await _pull(20)); axis(2, 0.0)
	bot.dead = true; await _start(1); axis(2, 0.6)
	say("STRENGTH look stick at 0.6 with no bot, 20 ticks: %.3f deg" % await _pull(20)); axis(2, 0.0); bot.dead = false

func _aim() -> void:
	_stub(); M = get_tree().root.find_child("Menus", true, false)
	# the mouse gets none of it
	await _start(0); fire(true); await tick(6)
	var a: float = await _pull(60); check("mouse, firing, still", absf(a) < 0.05, "view pulled %.2f deg" % a)
	await _start(0); fire(true); await real(600)
	axis(0, 0.45); await tick(2); axis(0, 0.0)
	a = await _pull(60); check("mouse, firing, the pad's stick is nudged", absf(a) < 0.05, "pulled %.2f deg" % a)
	await _start(0); axis(0, 0.45); await tick(2); axis(0, 0.0); await tick(2); move(Vector2(5, 0)); move(Vector2(-5, 0)); await tick(2); fire(true)
	a = await _pull(24, _fine)
	check("mouse picked up just after a pad nudge, fine aim while firing", absf(a) < 0.3, "pulled %.2f deg" % a)
	await _start(1); button(JOY_BUTTON_DPAD_DOWN, true); await tick(2); button(JOY_BUTTON_DPAD_DOWN, false); await real(600)
	for i in 40: _fine(i); await tick()
	check("fine mouse aim (3 counts a tick) counts as mouse use", not Game.player.using_pad, "using_pad %s" % Game.player.using_pad)
	await _start(0); k(KEY_D); await real(600); axis(0, 0.45); await tick(2); axis(0, 0.0); await tick(2)
	check("running on the keys, the pad's stick is nudged: the camera stays the keys' own", not Game.player.using_pad, "using_pad %s" % Game.player.using_pad)
	a = await _pull(150); say("INFO view turned %.1f deg in the next 2.5 s of the run" % a); k(KEY_D, false)
	# the pad keeps it
	await _start(1); axis(5, 1.0); axis(0, 0.9); await real(600); var n0: int = P498.switches
	move(Vector2(9, 0)); await real(60); var off: bool = not Game.player.using_pad
	await real(900)
	check("pad, firing and running, the mouse is nudged", Game.player.using_pad and not off, "prompts flipped %d times, pad in hand after 1 s: %s" % [P498.switches - n0, Game.player.using_pad])
	# the swap to the pad
	await _start(0); move(Vector2(9, 0)); await real(80); axis(2, 0.8)
	var ms: Array = await _until(true); axis(2, 0.0)
	check("look stick pushed 0.08 s after a mouse move and held", ms[0] <= 400 + 2 * ms[2], "takes over after %s" % ["%d ms (longest frame %d ms)" % [ms[0], ms[2]] if ms[0] < 3000 else "never"])
	await _start(0); await real(500); axis(2, 0.8); ms = await _until(true); axis(2, 0.0)
	check("look stick pushed with the mouse at rest", ms[1] <= 2, "%d ms, %d frames" % ms.slice(0, 2))
	await _start(0); move(Vector2(9, 0)); await real(80); button(JOY_BUTTON_DPAD_DOWN, true); ms = await _until(true); button(JOY_BUTTON_DPAD_DOWN, false)
	check("pad button pressed 0.08 s after a mouse move", ms[1] <= 2, "%d ms, %d frames" % ms.slice(0, 2))
	await _start(1); move(Vector2(9, 0)); ms = await _until(false)
	check("mouse moved with the pad at rest", ms[1] <= 2, "%d ms, %d frames" % ms.slice(0, 2))
	await _start(0); axis(2, 0.31); await tick(3); fire(true); await tick(3); fire(false); await real(600); move(Vector2(9, 0)); await real(600)
	check("a worn stick resting at 0.31 doesn't hold the hand", not Game.player.using_pad, "using_pad %s" % Game.player.using_pad); axis(2, 0.0)
	bot.remove_from_group("bots")
