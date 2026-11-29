extends Node3D
## Market Terrace sound (2026-11-29, art/sfx_new_features2.py; added by areas/y_terrace_look.gd). The crowd's
## chatter is crowd_audio.gd's; this is the rest of the market:
##   - a stall-activity bed (crates, cloth, cups, far cart wheels; no voices: mk_market_bed) on the Amb bus,
##     faded in while Vesk is in the market, softer while the bots hold it (the stalls were left in a hurry)
##   - wind through Parasol Lane and the bunting (mk_wind_canvas), a 3D loop high over the lane
##   - one-shots now and then from spots round the market: stall sounds (scales, crates, a cash tin, cups, an
##     awning rolled down: mk_stall), a kettle whistling at the tea stall (mk_kettle) and lantern clinks up in
##     the lantern crown and strings (mk_lantern_clink). Stall sounds only once the terrace is liberated (its
##     keepers are back); before that just the odd abandoned kettle and the lanterns.
##   - the Lantern Line (rooftop_run.gd): lanterns jingle (mk_lantern_jingle loop) while Vesk grinds it, with
##     a clink from the lanterns he passes
## Cost: one check at 4 Hz (is Vesk in the market rect), at most one one-shot every few seconds, two loops.
## `--no-new-sfx2` mutes it all (Snd.has_sound says no for mk_*); `--no-market-audio` leaves the node out.

const MARKET := Rect2(-106, 14, 62, 42)        # x -106..-44, z 14..56: shop-house row, terrace lane, bazaar
const STALLS := [Vector3(-71.0, 1.0, 40.4), Vector3(-82.3, 1.0, 43.4), Vector3(-89.6, 1.0, 50.2), Vector3(-104.6, 1.0, 52.5),
	Vector3(-60.5, 1.0, 38.0), Vector3(-77.0, 1.0, 37.4)]
const TEA_STALL := Vector3(-77.0, 1.2, 44.5)
const LANTERNS := [Vector3(-67.5, 5.6, 32.2), Vector3(-72.1, 6.2, 24.4), Vector3(-74.0, 3.4, 37.9), Vector3(-63.0, 3.4, 37.9),
	Vector3(-90.0, 4.0, 46.0)]
const WIND_AT := Vector3(-69.0, 7.5, 34.0)

var L: Node3D
var line_curve: Curve3D            # the Lantern Line's curve (player.rail.curve is the same object while on it)
var line_pts: Array = []
var bed: AudioStreamPlayer
var wind: AudioStreamPlayer3D
var inside := false
var check_t := 0.0
var shot_t := 4.0
var kettle_t := 20.0
var on_line := false
var clink_t := 0.0
var debug := OS.get_cmdline_user_args().has("--market-audio-debug")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-market-audio")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # so the bed and the jingle fade out under the pause menu
	if Snd.has_sound("mk_market_bed"):
		var s: AudioStream = (Snd.streams["mk_market_bed"] as AudioStream).duplicate()
		if "loop" in s: s.loop = true
		bed = AudioStreamPlayer.new(); bed.stream = s; bed.bus = "Amb"; bed.volume_db = -60.0; add_child(bed)

## the terrace's zone is done (systems/liberation.gd tells the director, which then plays the calm theme)
func _liberated() -> bool:
	var d: Node = Snd.director
	if d and is_instance_valid(d) and d.get("calm_areas") is Dictionary and (d.calm_areas as Dictionary).has("terrace"): return true
	return Game.is_complete("terrace")

func _process(dt: float) -> void:
	var p: Node3D = Game.player
	if p == null or not is_instance_valid(p): return
	check_t -= dt
	if check_t <= 0.0:
		check_t = 0.25
		var pp := p.global_position
		var now_in := MARKET.has_point(Vector2(pp.x, pp.z)) and pp.y > -4.0 and pp.y < 16.0
		if now_in != inside:
			inside = now_in
			if debug: print("[market-audio] inside=%s liberated=%s" % [inside, _liberated()])
			if inside and wind == null:
				wind = Snd.loop3("mk_wind_canvas", self, -6.0, 9.0, 45.0)
				if wind: wind.position = WIND_AT; wind.bus = "Amb"
			elif not inside and wind:
				wind.queue_free(); wind = null
	if bed:
		var want := (-8.0 if _liberated() else -15.0) if inside and not get_tree().paused else -60.0
		var v := Snd.fade_db(bed, want, dt * (12.0 if want > -59.0 else 20.0))
		if v > -59.0 and not bed.playing: bed.play(randf() * maxf(bed.stream.get_length() - 1.0, 0.0))
		elif v <= -59.5 and bed.playing: bed.stop()
	_line(p, dt)
	if not inside or Game.input_locked or get_tree().paused: return
	shot_t -= dt; kettle_t -= dt
	if kettle_t <= 0.0:
		kettle_t = randf_range(35.0, 60.0)
		Snd.at("mk_kettle", TEA_STALL, -3.0, 0.04, 5.0)
		return
	if shot_t > 0.0: return
	var lib := _liberated()
	shot_t = randf_range(3.0, 6.0) if lib else randf_range(6.0, 11.0)
	if lib and randf() < 0.65:
		if debug: print("[market-audio] t=%.0f stall" % (Time.get_ticks_msec() / 1000.0))
		Snd.at("mk_stall", _near(STALLS, p.global_position), -5.0, 0.1, 1.0)
	else:
		Snd.at("mk_lantern_clink", _near(LANTERNS, p.global_position), -6.0, 0.12, 1.0)

## a spot from the list, the nearer ones likelier (pick 2, keep the nearer)
func _near(arr: Array, to: Vector3) -> Vector3:
	var a: Vector3 = arr.pick_random(); var b: Vector3 = arr.pick_random()
	return a if a.distance_to(to) < b.distance_to(to) else b

func _line(p: Node3D, dt: float) -> void:
	if line_curve == null: return
	var riding: bool = p.get("riding") == true and not get_tree().paused and is_same((p.get("rail") as Dictionary).get("curve"), line_curve)
	if riding != on_line:
		on_line = riding
		if debug: print("[market-audio] lantern line ", riding)
		Snd.loop("mk_lantern_jingle", riding, -7.0)
		if riding: Snd.at("mk_lantern_clink", p.global_position + Vector3(0, -0.7, 0), -2.0, 0.1, 0.1)
	if not riding: return
	# a clink from the lantern he passes (they hang every ~2.2 m)
	clink_t -= dt
	if clink_t <= 0.0:
		clink_t = randf_range(0.5, 0.9)
		Snd.at("mk_lantern_clink", p.global_position + Vector3(0, -0.7, 0), -7.0, 0.15, 0.3)
