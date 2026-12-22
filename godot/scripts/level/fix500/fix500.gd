extends RefCounted
## fix500: from the testers' 12-22 battery reports.
## 1 (`--no-fix500` = off) life134's people turn to watch him ride a rail within 16 m, but idle223 eased anyone more than 11 m from him
##   back to their resting direction in the same frames, so many stopped half-way or ended up turned from him (life134-test's
##   now-and-then "faces him" FAIL). A person who is watching him now keeps watching; idle223 has them back once the watching ends.
## 2 Dev runs started with the wrong flags say so and stop with exit code 1, instead of waiting for ever or passing over it in
##   silence. None of that runs in play: each check sits behind a dev flag.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-fix500")

## life134: this crowd person is turning to follow him
static func hold(p: Dictionary) -> void: p.f500 = Engine.get_process_frames() + 2
## idle223: leave this person's direction alone for now
static func held(p: Dictionary) -> bool: return ON and int(p.get("f500", 0)) >= Engine.get_process_frames()

static func _args() -> PackedStringArray: return OS.get_cmdline_user_args()

static func stop(n: Node, why: String) -> void:
	print("[fix500] FAIL wrong flags: ", why)
	n.get_tree().quit(1)

## set-piece tests need the story, which `--no-bots` never starts (main.gd)
static func no_story(n: Node) -> bool:
	if not _args().has("--no-bots"): return false
	stop(n, "--setpiece-test and --setpiece-shot need the story, so run them without --no-bots")
	return true

## foley353-test judges the footsteps of vesk278's drive
static func no_drive(n: Node) -> bool:
	for a in _args(): if a == "--vesk278-drive" or a.begins_with("--vesk278-drive="): return false
	stop(n, "--foley353-test needs --vesk278-drive=1 (and --fixed-fps 60 before --); the full command is in foley353.gd")
	return true

## --story-from=<id>: an unknown id used to count every zone as done
static func bad_zone(n: Node, zones: Array, id: String) -> bool:
	for z in zones: if z.id == id: return false
	stop(n, "--story-from=%s is not a zone; the zones are %s" % [id, ", ".join(zones.map(func(z): return String(z.id)))])
	return true
