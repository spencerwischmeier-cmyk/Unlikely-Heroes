extends RefCounted
## phone120: phone-tier look (--quality=phone, or a phone browser). Does nothing on PC/web tiers.
## What the phone loses to the lighter renderer (no glow, no SSAO, lower 3D resolution) is bought back with
## settings only, no new resources, textures, lights or render targets (heap and frame cost unchanged):
##  - a small exposure/contrast/saturation lift on the environment, applied on top of whatever the area mood
##    wrote that frame (so mood blends keep working): phone stills ran ~5-8 % darker and flatter than desktop
##  - texture mip bias follows the 3D render scale (log2 of it), so textures stay as sharp as they would at
##    full resolution instead of going soft when the resolution scaler drops
## `--no-phone120` leaves it out. Test only: `--p120-lock=<scale>` freezes the adaptive scaler at that scale
## (software-rendered stills otherwise sink to the minimum scale and look blurrier than any real phone).
const Device := preload("res://scripts/device.gd")
const Grade := preload("res://scripts/level/phone120/phone120.gd")

static func build(L) -> void:
	if not Device.phone(): return
	var lock := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--p120-lock="): lock = a.substr(12)
	if OS.get_cmdline_user_args().has("--no-phone120"):
		if lock != "": _lock(L, float(lock))
		return
	var pre := Grade.new(); pre.name = "Phone120Pre"; pre.pre = true; pre.process_priority = -10000
	var post := Grade.new(); post.name = "Phone120Post"; post.process_priority = 10000
	pre.lock = float(lock) if lock != "" else 0.0
	L.add_child(pre); L.add_child(post)
	post.peer = pre; pre.peer = post

static func _lock(L, s: float) -> void:
	var g := Grade.new(); g.name = "Phone120Lock"; g.pre = true; g.process_priority = -10000; g.off = true
	g.lock = s
	L.add_child(g)
