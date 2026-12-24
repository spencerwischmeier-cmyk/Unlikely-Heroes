extends RefCounted
## a1109 (`--no-a1109` = off, PC only): a bot that jumps out from between props or off a railing (f914, f1079, f1107) is heard: the Roller's
## own spring, harder than its idle hops, and under it a scrape against the scrap. Before, only its landing made a sound.
## f914 tries every 0.6 s while a way fails, so one bot is heard once in EACH seconds at most.
const Device := preload("res://scripts/device.gd")
const SPRING := -8.0       # idle hops play at -12, waking from a daze at -6
const SCRAPE := -9.0
const EACH := 1.5
static var ON: bool = not OS.get_cmdline_user_args().has("--no-a1109") and Device.tier() == "pc"
static var _log: bool = OS.get_cmdline_user_args().has("--a1109-log")

static func hop(b: Node3D) -> void:
	if not ON: return
	var now := float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second
	if now - float(b.get_meta(&"a1109", -99.0)) < EACH: return
	b.set_meta(&"a1109", now)
	var S: Node = b.get_node("/root/Snd")      # (no autoload names here: probes started with -s load this before they exist)
	S.at("chars_roller_hop", b.global_position, SPRING, 0.12, 0.1)
	if S.has_sound("s496_skid"): S.at("s496_skid", b.global_position, SCRAPE, 0.12, 0.1)
	if _log: print("[a1109] %s heard at %s" % [b.name, b.global_position.snappedf(0.1)])
