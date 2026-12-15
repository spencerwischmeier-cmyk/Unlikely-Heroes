extends Node
## Mix guard (made by Snd; headless runs only). Works around a use-after-free in Godot 4.7's AudioServer
## that segfaulted long headless runs on the audio thread (story-auto in the boss fight, ~25 min in; the
## "/root: caller thread can't call propagate_notification()" line is the crash handler itself, running
## on that thread). Whenever a playing sound's volume or panning changes (every playing 3D player does,
## once per mix), the main thread swaps in a new bus-details block, and AudioServer.update() at the end
## of the frame deletes the old one two frames later without taking the mixer lock. If the mix thread
## was preempted for those two frames while copying the old block (a loaded machine, ~7 ms headless
## frames), it reads freed memory (AudioServer::_mix_step, `bus_details = *bus_details_ptr`).
##
## Fix: hold the mixer lock (AudioServer.lock()) from the end of each frame's process step to the start
## of the next frame, so AudioServer.update() never runs while a mix is in flight. The engine's idle
## sleep (low_processor_usage_mode_sleep_usec, which comes after update() and would sit inside the lock)
## is turned off and done here instead, lock released, so frame pacing stays the same.
##
## Headless only by default: on a real audio driver even a short hold can cost a buffer (CoreAudio skips
## a mix it can't lock), and a real machine almost never stalls its audio thread for two whole frames.
## `--audio-guard` forces it on with a window, `--no-audio-guard` turns it off.
## Repro: gdb with a breakpoint at that copy whose commands `call (int)usleep(30000)` (stalls only the
## mix thread) and GLIBC_TUNABLES=glibc.malloc.tcache_count=0:glibc.malloc.perturb=165 crashes the boss
## arena within a minute without the guard; with it, none in thousands of stalls.

var locked := false
var sleep_us := 0
var last_open := 0

static func wanted() -> bool:
	var a := OS.get_cmdline_user_args()
	if a.has("--no-audio-guard"): return false
	return DisplayServer.get_name() == "headless" or a.has("--audio-guard")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1 << 30          # the very last _process of the frame
	sleep_us = OS.low_processor_usage_mode_sleep_usec
	OS.low_processor_usage_mode_sleep_usec = 0
	get_tree().process_frame.connect(_open)
	get_tree().physics_frame.connect(_open)
	last_open = Time.get_ticks_usec()

func _process(_dt: float) -> void:
	# (with an fps cap the engine sleeps after update(): no lock then, the mixer needs that time)
	if not locked and Engine.max_fps <= 0:
		AudioServer.lock(); locked = true

## start of the next frame: let the mixer run, then the idle sleep the engine would have done
func _open() -> void:
	if not locked: return
	AudioServer.unlock(); locked = false
	var now := Time.get_ticks_usec()
	if now - last_open < sleep_us: OS.delay_usec(sleep_us - (now - last_open))
	last_open = Time.get_ticks_usec()

## fixquit412: let the mixer lock go now (a thread that needs it is about to be joined: prophitch408's decode on quit,
## where the frame ended with the lock held and the tree is torn down before this node's own _exit_tree)
func release() -> void:
	if locked: AudioServer.unlock(); locked = false

func _exit_tree() -> void:
	if locked: AudioServer.unlock(); locked = false
	OS.low_processor_usage_mode_sleep_usec = sleep_us

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and locked: AudioServer.unlock(); locked = false
