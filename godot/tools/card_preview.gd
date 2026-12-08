extends Node
## Boss card preview (card47): `godot --path godot res://tools/card_preview.tscn -- --bg=<png> --shot=<dir> [--at=0.5,1.0,2.0]`
## Plays scripts/cutscene/boss_card.gd over a still frame and saves a png at each card time. No level needed.
var ct := 0.0
var playing := "card"
var root_ui: Control
var card: Control
var shots: Array = []
var dir := "/tmp/card"
func ffwd() -> bool: return false
func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.contains("="): args[a.substr(2, a.find("=") - 2)] = a.substr(a.find("=") + 1)
	dir = args.get("shot", dir); DirAccess.make_dir_recursive_absolute(dir)
	for t in String(args.get("at", "0.4,0.9,1.5,2.4,3.2")).split(","): shots.append(float(t))
	var cl := CanvasLayer.new(); add_child(cl)
	root_ui = Control.new(); root_ui.set_anchors_preset(Control.PRESET_FULL_RECT); cl.add_child(root_ui)
	var bg := TextureRect.new(); bg.set_anchors_preset(Control.PRESET_FULL_RECT); bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.texture = ImageTexture.create_from_image(Image.load_from_file(args.get("bg", "")))
	root_ui.add_child(bg)
	for i in 3: await get_tree().process_frame
	card = load("res://scripts/cutscene/boss_card.gd").new()
	card.setup(self, null, {title = "CRANE BOT", plate = "GRUDD INDUSTRIES  ·  CRANE UNIT 07  ·  40 TON CLASS",
		tag_head = "SAFETY INSPECTION", tag = ["Lifts forty tons.", "Drops them on purpose."], stamp = "NOPE"})
	root_ui.add_child(card)
func _process(dt: float) -> void:
	if card == null: return
	ct += 1.0 / 30.0
	if not shots.is_empty() and ct >= shots[0]:
		var t: float = shots.pop_front()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/card_%.1f.png" % [dir, t])
		if shots.is_empty(): get_tree().quit()
