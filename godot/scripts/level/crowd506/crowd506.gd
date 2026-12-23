extends RefCounted
## crowd506: about three in four of the crowd's people near Vesk are outside the picture. They walk, turn and look round every
## other frame with the time saved up, in all four scripts that move them (panic/crowd, life107, crowd256, farlife360): a
## person skipped by the crowd this frame is skipped by the others too, because those read the walking speed from
## the way covered since the last frame. crowd498 knows who is outside the picture (4 m or more).
## Not below 40 fps (the steps would get long), not for people boarding the shuttle. `--no-crowd506`.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-crowd506")
const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const C498 := preload("res://scripts/level/crowd498/crowd498.gd")
const O620 := preload("res://scripts/level/o620/o620.gd")
const LONG := 0.025

## the time this person steps by this frame, or -1: not this frame
static func turn(p: Dictionary, dt: float) -> float:
	if O620.ON:      # o620: the same, with the cheap questions first
		if p.rest506:
			var sum: float = dt + p.t506
			p.t506 = 0.0; p.rest506 = false; p.dt506 = sum
			return sum
		if ON and p.off and (Engine.get_process_frames() + int(p.phase)) % 2 == 1 and p.active and dt < LONG and p.state != "board" and p.state != "gone" and C498.off(p.pos):
			p.t506 = dt; p.rest506 = true
			return -1.0
		p.dt506 = dt
		return dt
	var all: float = dt + p.get("t506", 0.0)
	# (the same frames crowd498 moves their bones on: those with frame % 4 == phase % 4)
	if ON and p.off and p.active and p.state != "board" and p.state != "gone" and all == dt and dt < LONG and (Engine.get_process_frames() + int(p.phase)) % 2 == 1 and C498.off(p.pos):
		p.t506 = all; p.rest506 = true
		return -1.0
	p.t506 = 0.0; p.rest506 = false; p.dt506 = all
	return all

## the same for the scripts that run after the crowd
static func after(p: Dictionary, dt: float) -> float:
	if not ON or not p.has("dt506"): return dt
	return -1.0 if p.rest506 else F887.cap(p.dt506)
