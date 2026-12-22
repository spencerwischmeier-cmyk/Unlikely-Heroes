extends Node
## rest274: things that should sit still, stay still (Skyharbor). Off with `--no-rest274`; `--rest274-log` prints what it did.
## Skyharbor has no RigidBody3D: every loose prop is scripted (react44/71/73 tumble and swing, debris236 scrap bits, the life
## passes' bobs and sways, mach230 machinery), so there is no physics solver to jitter, sink or keep bodies awake. What the
## probes (rest274_probe.gd per spot, rest274_drift.gd over a whole session) did find is listed with each fix below.
##   SLEEP   Chaos nodes (layout/chaos.gd, the panic leftovers) ran _process every frame for their fire lights and stuttering
##           signs, also the ones that have neither (most of them). Those now sleep.
##   UNSEEN  a knocked react44 prop "went home" (a small scale pop at its home spot) and a broken react73 pot grew back as soon
##           as Vesk was 12-14 m away, often right in the middle of the picture. Both now also wait until the spot is off
##           screen or more than 40 m from the lens (one line each in react44.gd / react73.gd asks `seen`).
## Cost: one pass a frame after load and again at 3 s and 10 s; `seen` is a frustum test.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-rest274")
const SEEN_R := 40.0

var log_on := OS.get_cmdline_user_args().has("--rest274-log")
var stats := { chaos_slept = 0, chaos_awake = 0 }
static var held := 0          # returns / regrows put off because the spot was on screen (for the report)

## true while `p` is in the camera's picture and near enough to notice a pop there
static func seen(p: Vector3) -> bool:
	if not ON: return false
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null: return false
	var cam := tree.root.get_viewport().get_camera_3d()
	if cam == null: return false
	if cam.global_position.distance_to(p) > SEEN_R: return false
	var vis := cam.is_position_in_frustum(p) or cam.is_position_in_frustum(p + Vector3(0, 0.6, 0))
	if vis: held += 1
	return vis

func _ready() -> void:
	held = 0
	for w in [0.0, 3.0, 10.0]:
		if w > 0.0: await get_tree().create_timer(w - (3.0 if w > 3.0 else 0.0)).timeout
		else: await get_tree().process_frame
		_sleep_chaos()
	if log_on: print("[rest274] chaos slept %d, still awake (fires / signs) %d" % [stats.chaos_slept, stats.chaos_awake])

func _sleep_chaos() -> void:
	var L := get_parent()
	stats.chaos_slept = 0; stats.chaos_awake = 0
	var F506 := preload("res://scripts/level/first506/first506.gd")      # first506: boot299's kept list, not a search
	for c in preload("res://scripts/level/boot299/boot299.gd").kept(L, "chaos") if F506.ON else L.find_children("Chaos_*", "Node3D", true, false):
		if c.get("fires") == null: continue
		var live := false
		for f in c.fires: if is_instance_valid(f.light): live = true
		if not (c.signs as Array).is_empty(): live = true
		if live: stats.chaos_awake += 1; continue
		c.set_process(false); stats.chaos_slept += 1
