extends CanvasLayer
## Running out of hull: the world slows, the screen fades to black, Vesk is patched up at the last
## checkpoint and it fades back in (instead of snapping him there mid-hit). Bots hold still meanwhile.
## UX pass (`--no-ux-pass` off): a small card says what happened as it fades back in ("PATCHED UP" at the
## last checkpoint, and that sprockets and finds are kept), so the jump in place doesn't read as a glitch.

const Resp201 := preload("res://scripts/level/resp201/resp201.gd")   # resp201: unlock once the fade-in is under way (`--no-resp201`)
const F885 := preload("res://scripts/level/f885/f885.gd")   # f885: a cutscene that begins under it (`--no-f885`)

var fade: ColorRect
var busy := false

func _ready() -> void:
	layer = 90
	fade = ColorRect.new(); fade.color = Color(0.02, 0.03, 0.06, 0.0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT); fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	Game.player_downed.connect(_downed)
	Game.cutscene_started.connect(func(_id): if busy and F885.ON: Engine.time_scale = 1.0)

func _downed() -> void:
	if busy: return
	if preload("res://scripts/level/f886/f886.gd").scene(): preload("res://scripts/level/f886/f886.gd").patch_up(self); return   # f886
	busy = true
	Snd.bark("dodger", "fall", 0.0)
	Engine.time_scale = 0.3
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(fade, "color:a", 1.0, 0.6).set_ease(Tween.EASE_IN)
	await tw.finished
	if not F885.in_scene(): Game.input_locked = true
	Engine.time_scale = 1.0
	if Game.combat: Game.combat.revive()
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 0.4, false, false, true): return
	var scene: bool = F885.in_scene()     # it unlocks when it ends
	if not Resp201.late_unlock() and not scene: Game.input_locked = false
	if not scene and not OS.get_cmdline_user_args().has("--no-ux-pass") and Game.hud and Game.hud.has_method("toast"):
		Game.hud.toast("PATCHED UP", "Back at the last checkpoint. Sprockets and finds kept.", Color(1.0, 0.75, 0.45), 3.0, "hull")
	var tw2 := create_tween().set_ignore_time_scale(true)
	tw2.tween_property(fade, "color:a", 0.0, 0.5).set_ease(Tween.EASE_OUT)
	if Resp201.late_unlock() and not scene: await Resp201.unlock_after(self, 0.3)   # resp201: once the picture is back (not if a cutscene took the lock)
	if tw2.is_running() or not preload("res://scripts/level/cpfeel404/cpfeel404.gd").ON: await tw2.finished   # cpfeel404: a hitch at the fade-in could end it during unlock_after's wait, and then this waited forever (busy stuck: the next knockout never came)
	busy = false
	if preload("res://scripts/level/f1041/f1041.gd").down(): _downed()     # f1041: knocked out again while this one was still fading
