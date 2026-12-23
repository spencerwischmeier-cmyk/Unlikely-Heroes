extends "res://scripts/level/hud283/hud283_log.gd"
## i674 logger (`--i674-log=<dir>`, dev), on top of hud283's: what stands in the middle of the picture during a fight.
## Run a fight under xvfb with the 3D picture off, so that only the display is drawn:
##   xvfb-run godot --path . --rendering-method gl_compatibility --resolution 1280x720 -- --no-title --no-cutscenes --no-capture
##     --quality=pc --draw309-pc --enemy-test=zone --story-from=<zone> --et-bot --et-god --i674-log=<dir>   (`--enemy-test=boss`: the Crane Bot)
## The middle is the box MID of the screen (36 % wide, 44 % high) round the aim point. Two measures:
##   by element   every frame of a fight: hud283's list of what shows, plus the words that float in the world (Label3D drawn
##                through walls), and how long each one reaches into the box
##   by pixel     four times a second: the share of the box that anything is drawn on, whoever drew it, the crosshair's own
##                disc left out. Catches what no list knows about. The worst moments are saved as stills with their list.
## `--i674-words` leaves the 3D picture on for the words alone, so the pixels and the stills have them too.
const MID := Rect2(0.32, 0.28, 0.36, 0.44)
const CROSS := 0.075           # radius of the crosshair's disc, of the screen's height
const STILLS := 10
var dir := ""
var _mid := {}                 # element -> [seconds in the box during a fight, times it came in, most of the box it covered, example]
var _was := {}
var _clock := 0.0
var _wover := 0.0              # seconds two words stood on each other, summed over pairs
var _ft := 0.0
var _px: Array = []            # share of the box drawn on, a sample each
var _worst: Array = []         # [share, name]
var _n := 0
var _clear := Color()
var _blank: Environment = null
var _words_too := OS.get_cmdline_user_args().has("--i674-words")

static func arg() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--i674-log="): return a.get_slice("=", 1)
	return ""

func _ready() -> void:
	super._ready()
	dir = arg(); DirAccess.make_dir_recursive_absolute(dir)
	if not _words_too: get_viewport().disable_3d = true
	_clear = ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color")

func _box() -> Rect2:
	var vs := get_viewport().get_visible_rect().size
	return Rect2(MID.position * vs, MID.size * vs)

## words that float in the world and are drawn through walls: damage numbers, callouts, name tags
func _words() -> Dictionary:
	var out := {}
	var cam := get_viewport().get_camera_3d()
	if cam == null: return out
	for l: Label3D in _labels():
		if not is_instance_valid(l) or not l.is_visible_in_tree() or l.modulate.a * (1.0 - l.transparency) < 0.1 or l.text == "": continue
		var at := l.global_position
		if cam.is_position_behind(at) or cam.global_position.distance_to(at) > 60.0: continue
		var px := absf(cam.unproject_position(at + cam.global_basis.y).y - cam.unproject_position(at).y) * l.pixel_size
		var sz := l.font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size) if l.font else ThemeDB.fallback_font.get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size)
		sz *= px
		var kind := "number" if l.text.is_valid_float() else "word:" + l.text.left(18).replace("\n", " ")
		out["%s#%d" % [kind, l.get_instance_id()]] = Rect2(cam.unproject_position(at) - sz * 0.5 - Vector2(0, l.offset.y * px), sz)
	return out

func _labels() -> Array:
	return Game.combat.get_children().filter(func(c): return c is Label3D) if Game.get("combat") else []

func _process(dt: float) -> void:
	super._process(dt)
	if _words_too:      # the lens sees the words and nothing else of the world, from the start (the whole level is too slow to draw)
		var cam := get_viewport().get_camera_3d()
		if cam:
			cam.cull_mask = 1 << 12
			if _blank == null:
				_blank = Environment.new(); _blank.background_mode = Environment.BG_COLOR; _blank.background_color = _clear
			cam.environment = _blank
		if Game.main and Game.main.get("sun"): Game.main.sun.visible = false
		for l: Label3D in _labels(): l.layers = 1 << 12
	var h = Game.hud
	if _done or h == null or Game.get("in_cutscene") or get_tree().paused: return
	var h93 = h.get("h93")
	if h93 == null or not h93.in_combat(): _was = {}; return
	var real := dt / maxf(Engine.time_scale, 0.01)
	_ft += real; _clock += real
	var box := _box(); var now := {}
	var els := _els(); var ws := _words(); els.merge(ws)
	var wk := ws.keys().filter(func(k): return String(k).begins_with("word"))
	for a in wk.size():
		for b in range(a + 1, wk.size()):
			var ra: Rect2 = ws[wk[a]]; var rb: Rect2 = ws[wk[b]]
			if ra.intersection(rb).get_area() > 0.12 * minf(ra.get_area(), rb.get_area()): _wover += real
	for k in els:
		var name_ := String(k).get_slice("#", 0)
		var ix: Rect2 = (els[k] as Rect2).intersection(box)
		if not ix.has_area(): continue
		now[k] = true
		var b := name_.rstrip("0123456789")
		if not _mid.has(b): _mid[b] = [0.0, 0, 0.0, ""]
		_mid[b][0] += real
		if not _was.has(k): _mid[b][1] += 1
		var share := ix.get_area() / box.get_area()
		if share > _mid[b][2]: _mid[b][2] = share; _mid[b][3] = _txt(String(k))
	_was = now
	if _clock >= 0.25: _clock = 0.0; _pixels(els)

func _pixels(els: Dictionary) -> void:
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty(): return
	img.convert(Image.FORMAT_RGB8)
	var W := img.get_width(); var H := img.get_height()
	var x0 := int(MID.position.x * W); var x1 := int(MID.end.x * W); var y0 := int(MID.position.y * H); var y1 := int(MID.end.y * H)
	var data := img.get_data(); var hit := 0; var all := 0; var rr := CROSS * H * CROSS * H
	for y in range(y0, y1, 4):
		for x in range(x0, x1, 4):
			if (x - W * 0.5) * (x - W * 0.5) + (y - H * 0.5) * (y - H * 0.5) < rr: continue
			all += 1
			var i := (y * W + x) * 3
			if absi(data[i] - _clear.r8) + absi(data[i + 1] - _clear.g8) + absi(data[i + 2] - _clear.b8) > 90: hit += 1
	var share := float(hit) / maxi(all, 1)
	_px.append(share)
	if share < 0.02 or (_worst.size() >= STILLS and share <= float(_worst[-1][0])): return
	var nm := "%03d" % _n; _n += 1
	img.save_jpg("%s/%s.jpg" % [dir, nm], 0.8)
	_worst.append([share, nm, ", ".join(els.keys().map(func(k): return String(k).get_slice("#", 0)))])
	_worst.sort_custom(func(a, b): return a[0] > b[0])
	if _worst.size() > STILLS: DirAccess.remove_absolute("%s/%s.jpg" % [dir, _worst.pop_back()[1]])

func _summary() -> void:
	if _done: return
	super._summary()
	_px.sort()
	var over := _px.filter(func(v): return v > 0.02).size()
	print("[i674] fight %.0f s, %d samples: middle drawn on (over 2 %%) in %.1f %% of them; median %.2f %%, 95th %.2f %%, most %.1f %%" % [_ft, _px.size(), 100.0 * over / maxi(_px.size(), 1), _at(0.5) * 100.0, _at(0.95) * 100.0, _at(1.0) * 100.0])
	var ks := _mid.keys(); ks.sort_custom(func(a, b): return _mid[a][0] > _mid[b][0])
	for k in ks: print("[i674] in the middle %-34s %6.1f s  %3d times  up to %4.1f %%  %s" % [k, _mid[k][0], _mid[k][1], _mid[k][2] * 100.0, _mid[k][3]])
	print("[i674] words on top of each other %.1f s" % _wover)
	for w in _worst: print("[i674] still %s %.1f %%: %s" % [w[1], w[0] * 100.0, w[2]])

func _at(q: float) -> float: return 0.0 if _px.is_empty() else float(_px[mini(int(q * _px.size()), _px.size() - 1)])
