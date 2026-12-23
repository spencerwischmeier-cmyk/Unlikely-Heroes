extends RefCounted
## o958 (2026-12-23, `--no-o958` = off): while a side job or a City Run is on, its card was drawn afresh every frame, 0.3 to 0.4 ms, nearly
## all of it for the parts that never change during a run: the panel, the round badge, the icon and the name. Those now sit on an item of
## their own right behind the card, drawn again only when `key` changes (another run, the screen's width, the text size). The clock and the
## line under the name are drawn every frame as before. Hooks: side_jobs.gd _draw_card, roam496.gd _draw_over.
## Costs: `--o958-probe=<ids>` (o958_probe.gd). Same picture with and without: `--o958-same=<prefix>` (o958_same.gd).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o958")

## called from `card`'s own draw. The item has not been drawn yet this frame, so it still shows in the same one.
static func face(card: Control, key: Array, paint: Callable) -> void:
	var f: Control = card.get_node_or_null("O958Face")
	if f == null:
		f = Control.new(); f.name = "O958Face"; f.set_anchors_preset(Control.PRESET_FULL_RECT); f.mouse_filter = Control.MOUSE_FILTER_IGNORE
		f.show_behind_parent = true
		f.draw.connect(func(): if f.has_meta("paint"): (f.get_meta("paint") as Callable).call(f))
		card.add_child(f)
	if f.visible and f.has_meta("key") and f.get_meta("key") == key: return
	f.set_meta("key", key); f.set_meta("paint", paint)
	f.visible = true; f.queue_redraw()

static func gone(card: Control) -> void:
	var f: Control = card.get_node_or_null("O958Face")
	if f and f.visible: f.visible = false
