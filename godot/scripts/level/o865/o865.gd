extends RefCounted
## o865 (2026-12-23, `--no-o865` = off): the HUD worked out the corner points of 57 to 68 rounded boxes, and the shades of its
## panels, again in every fight frame. Nearly all of them are the same numbers as the frame before: they are kept now, by their
## numbers (place, size, corner, slant, shade), so what is drawn and when is unchanged. A box that moves or fades is worked out
## as before. KEEP boxes at most, then it starts afresh.
## `--o865-check`: works every kept one out again and compares. `--o865-log`: boxes, share kept and time per 600 frames (with
## `--no-o865` too).
const HD := "res://scripts/ui/hud_draw.gd"
const KEEP := 1200
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o865")
static var CHECK: bool = OS.get_cmdline_user_args().has("--o865-check")
static var LOG: bool = OS.get_cmdline_user_args().has("--o865-log")
static var USE: bool = ON or LOG
static var boxes := {}
static var panels := {}
static var hd: GDScript = null
static var n := {box = 0, panel = 0, made_box = 0, made_panel = 0, wrong = 0}

static func box(r: Rect2, rad: float, skew: float, pivot_y: float, seg: int) -> PackedVector2Array:
	if not LOG: return _box(r, rad, skew, pivot_y, seg)
	var t := Time.get_ticks_usec()
	var out := _box(r, rad, skew, pivot_y, seg) if ON else _hd().rrect_new(r, rad, skew, pivot_y, seg) as PackedVector2Array
	_count("box", t)
	return out

static func _box(r: Rect2, rad: float, skew: float, pivot_y: float, seg: int) -> PackedVector2Array:
	var key := [r, rad, skew, pivot_y, seg]
	var had = boxes.get(key)
	if had != null:
		if CHECK and had != _hd().rrect_new(r, rad, skew, pivot_y, seg): n.wrong += 1; push_error("o865: a kept box differs")
		return had
	if boxes.size() >= KEEP: boxes.clear()
	if LOG: n.made_box += 1
	had = _hd().rrect_new(r, rad, skew, pivot_y, seg)
	boxes[key] = had
	return had

static func panel(r: Rect2, rad: float, skew: float, alpha: float, top: Color, bot: Color) -> Array:
	if not LOG: return _panel(r, rad, skew, alpha, top, bot)
	var t := Time.get_ticks_usec()
	var out := _panel(r, rad, skew, alpha, top, bot) if ON else _hd().panel_new(r, rad, skew, alpha, top, bot) as Array
	_count("panel", t)
	return out

static var _us := {box = 0, panel = 0}
static var _f0 := 0
static func _count(k: String, t: int) -> void:
	_us[k] += Time.get_ticks_usec() - t
	n[k] += 1
	var f := Engine.get_process_frames()
	if f - _f0 < 600: return
	var d := float(f - _f0)
	print("[o865] a frame: %.1f boxes %.0f us, %.1f panels %.0f us; made new %.1f boxes, %.2f panels; kept %d + %d; wrong %d" % [n.box / d, _us.box / d, n.panel / d, _us.panel / d, n.made_box / d, n.made_panel / d, boxes.size(), panels.size(), n.wrong])
	_f0 = f; _us = {box = 0, panel = 0}
	n = {box = 0, panel = 0, made_box = 0, made_panel = 0, wrong = n.wrong}

static func _panel(r: Rect2, rad: float, skew: float, alpha: float, top: Color, bot: Color) -> Array:
	var key := [r, rad, skew, alpha, top, bot]
	var had = panels.get(key)
	if had != null:
		if CHECK and had != _hd().panel_new(r, rad, skew, alpha, top, bot): n.wrong += 1; push_error("o865: a kept panel differs")
		return had
	if panels.size() >= KEEP / 4: panels.clear()
	if LOG: n.made_panel += 1
	had = _hd().panel_new(r, rad, skew, alpha, top, bot)
	panels[key] = had
	return had

static func _hd() -> GDScript:
	if hd == null: hd = load(HD)
	return hd
