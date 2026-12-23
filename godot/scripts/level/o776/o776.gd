extends Node
## o776 (2026-12-23): the bones of people outside the picture move four times less often. `--no-o776` = off. PC only.
## Counted with o776_census.gd at eight places, 25 of the 25-45 bone passes a frame were for people nobody could see.
##   Crowd, Life48   crowd498 already moved them only every 4th (6th) frame while off screen, with the time saved up. Now it is every
##                   EVERY-th: crowd.gd and life48.gd ask gap().
##   Life43, Mabbet  the street scenes (chats, vendors, the ladder, the fisher) and the side-job man played every frame wherever
##                   the camera was. mine() puts their players on this node's list, which gives them the same rest.
## "Off screen" is crowd498's: 4 m or more outside the view, so a shadow never shows a resting body. On the frame a person
## comes back they first catch up on the time saved up, so clips are where they would have been.
const Device := preload("res://scripts/device.gd")
const C498 := preload("res://scripts/level/crowd498/crowd498.gd")
const IDLE := AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
const MANUAL := AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
const EVERY := 16              # frames (a multiple of crowd498's 4 and crowd506's 2: they rest in step)
const EVERY48 := 18            # frames, for life48 (a multiple of its 6)
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o776") and Device.tier() == "pc"
static var _new: Array = []    # [AnimationPlayer, body] handed over since the last frame
var _list: Array = []          # [player, body, time saved up, resting, its frame]

## frames between two bone passes of someone off screen; `old` is what it was
static func gap(old: int) -> int: return (EVERY if old == 4 else EVERY48) if ON else old

## `ap` belongs to someone whose player runs by itself all the time
static func mine(ap: AnimationPlayer, body: Node3D) -> void:
	if ON and ap != null: _new.append([ap, body])

func _ready() -> void: process_priority = 50      # after the scripts that move them

func _process(dt: float) -> void:
	if not _new.is_empty():
		var later: Array = []
		for e in _new:
			if not is_instance_valid(e[0]) or not is_instance_valid(e[1]): continue
			if get_parent().is_ancestor_of(e[1]): _list.append([e[0], e[1], 0.0, false, _list.size() % EVERY])
			else: later.append(e)            # not in the level yet, or in the one being loaded
		_new = later
	var fr := Engine.get_process_frames() % EVERY
	for i in range(_list.size() - 1, -1, -1):
		var r: Array = _list[i]
		if not is_instance_valid(r[0]) or not is_instance_valid(r[1]): _list.remove_at(i); continue
		var ap: AnimationPlayer = r[0]; var body: Node3D = r[1]
		if not body.is_inside_tree(): continue
		var off: bool = ON and body.is_visible_in_tree() and C498.off(body.global_position)      # (hidden: anim505 stops them)
		if r[3]:
			if ap.callback_mode_process != MANUAL: r[3] = false; r[2] = 0.0; continue        # somebody else took it over
			r[2] += dt
			if not off:
				r[3] = false; ap.callback_mode_process = IDLE; ap.advance(r[2]); r[2] = 0.0
			elif fr == r[4]: ap.advance(r[2]); r[2] = 0.0
		elif off and ap.active and ap.callback_mode_process == IDLE:
			r[3] = true; r[2] = 0.0; ap.callback_mode_process = MANUAL
