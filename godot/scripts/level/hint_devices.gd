extends Node
## Tutorial hint signs that name a button word it for the device in hand: keyboard and mouse, gamepad or
## touch (same rule as the HUD's player._btn(): touch via Device.touch(), pad via player.using_pad).
## Level code calls L.hint_sign_dev({kb = "...", pad = "...", touch = "..."}, pos, yaw); the sign is built
## with the current device's wording, and one watcher node per level swaps the text on both faces when the
## player picks up a pad, goes back to the keyboard or first touches the screen. When the sign pass
## (areas/zz_signs.gd) stood an auto board behind the lettering, the board and its posts are rebuilt for
## the new wording so it never spills past the edge.
## `--no-hint-devices` keeps the keyboard wording everywhere; `--hint-device=kb|pad|touch` forces one (tests);
## `--hint-swap=pad|touch` builds the signs with keyboard wording and switches on the first tick (tests the
## runtime re-wording and board rebuild, e.g. with --sign-tour).

const Device := preload("res://scripts/device.gd")
const Signs := preload("res://scripts/level/areas/zz_signs.gd")

var labels: Array = []      # [Label3D, variants]
var cur := ""
var _binds := 0               # a11y495: the bindings the wording was made with
var t := 0.0
static var _built := false   # for --hint-swap: keyboard wording until the watcher is running

static func device() -> String:
	var args := OS.get_cmdline_user_args()
	if args.has("--no-hint-devices"): return "kb"
	for a in args:
		if a.begins_with("--hint-device="): return a.substr(14)
		if a.begins_with("--hint-swap="): return a.substr(12) if _built else "kb"
	if Device.touch(): return "touch"
	var p = Game.player if Game else null
	if p != null and p.get("using_pad") == true: return "pad"
	return "kb"

static func pick(v: Dictionary, dev := "") -> String:
	if dev == "": dev = device()
	var s: String = v.get(dev, v.get("kb", ""))
	if dev == "kb": return preload("res://scripts/level/truth302/truth302.gd").kb(s)   # truth302: the keys as the player bound them
	return preload("res://scripts/pad.gd").fill(s) if dev == "pad" else s   # pad48: "{jump}" -> the button it is on now

## the level's watcher (made on first use)
static func watch(L: Node, l: Label3D, v: Dictionary) -> void:
	var w: Node = L.get_node_or_null("HintDevices")
	if w == null:
		w = Node.new(); w.name = "HintDevices"; w.set_script(load("res://scripts/level/hint_devices.gd"))
		L.add_child(w)
	w.labels.append([l, v])

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	cur = device(); _binds = preload("res://scripts/level/a11y495/a11y495.gd").binds_sig()

func _process(dt: float) -> void:
	_built = true
	t -= dt
	if t > 0.0: return
	t = 0.25
	var d := device()
	var b := preload("res://scripts/level/a11y495/a11y495.gd").binds_sig()
	if d == cur and b == _binds: return   # a11y495: a key rebound in the menu rewords the signs too
	cur = d; _binds = b
	for e in labels:
		var l: Label3D = e[0]
		if not is_instance_valid(l): continue
		var txt := pick(e[1], d)
		if l.text != txt: _retext(l, txt)

## new wording on a label; rebuild the auto board (and the posts, for the face that owns them)
func _retext(l: Label3D, txt: String) -> void:
	l.text = txt
	if not l.has_meta("sign_board_added"): return
	var old := l.get_node_or_null("SignBoard")
	var vis_end := 0.0
	if old:
		for g in old.find_children("*", "GeometryInstance3D", true, false): vis_end = maxf(vis_end, (g as GeometryInstance3D).visibility_range_end)
		l.remove_child(old); old.queue_free()
	var posts: Node3D = l.get_meta("hint_posts_for") if l.has_meta("hint_posts_for") else null
	if posts:
		for c in posts.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).visible: posts.remove_child(c); c.queue_free()
	Signs._auto_board(l, str(l.get_meta("sign_style", "enamel")))
	if vis_end > 0.0:
		var nodes: Array = []
		var nb := l.get_node_or_null("SignBoard")
		if nb: nodes += nb.find_children("*", "GeometryInstance3D", true, false)
		if posts: nodes += posts.get_children().filter(func(c): return c is MeshInstance3D and c.visible)
		for g in nodes:
			(g as GeometryInstance3D).visibility_range_end = vis_end
			(g as GeometryInstance3D).visibility_range_end_margin = 8.0
