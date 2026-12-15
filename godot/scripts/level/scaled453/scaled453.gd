extends RefCounted
## scaled453 (`--no-scaled453`, PC only): two fixes found by boss449.
##   1. Stretched-line pieces built as Basis(Quaternion(UP, dir)).scaled(Vector3(w, len, w)). Godot 4's scaled() scales
##      along the WORLD axes (rows), not the piece's own, so only a vertical piece got its length: a level one came out
##      as a short stub (its own 1 m mesh, stretched sideways), a slanted one short and leaning. line() stretches it
##      along itself (scaled_local), as was meant. Used by: Dodger's snag beam on the stunned Crane Bot
##      (crane_finale), pylon discharge arcs (hazards/pylon_kinds), the swing rope pieces (fix399).
##   2. The Crane Bot's fall: Dodger's find pins (sprocket/washer diamonds with distances) sat in a row across the
##      middle of the screen over the falling crane. hold_pins(): while the crane falls they aren't drawn and their
##      timers wait, so they come back after the beat for their full time.
## (combat.gd's enemy bolt also uses scaled(), but there the result is what the shot has always looked like: a 1.4 m
## streak, flat on the level; a local scale would halve its length. Left as is, see the boss/scaled453 report.)
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-scaled453")
static var PC := not Device.phone()

## a unit-length piece along local Y (Y-axis mesh 1 m long) aimed along `dir`, `s` = (width, length, width)
## any aimed basis stretched along its own axes (the Crew Chief's charge lane: a 1.7 x 1 m box aimed with looking_at and
## stretched to the lane's length on its local Z; with scaled() a charge along world X drew a 1 m band, 17 m wide, across it)
static func local(b: Basis, s: Vector3) -> Basis:
	return b.scaled_local(s) if ON and PC else b.scaled(s)

static func line(dir: Vector3, s: Vector3) -> Basis:
	var q := Basis(Quaternion(Vector3.UP, dir.normalized()))
	return q.scaled_local(s) if ON and PC else q.scaled(s)

const TAIL_MS := 1500           # and through the blow-apart burst after it
static var _fall_ms := -100000

static func hold_pins(tree: SceneTree) -> bool:
	if not ON or not PC or tree == null: return false
	var b := tree.get_first_node_in_group("boss")
	if b is Node3D and String(b.get("state")) == "dying" and (b as Node3D).is_visible_in_tree(): _fall_ms = Time.get_ticks_msec()
	var h := Time.get_ticks_msec() - _fall_ms < TAIL_MS
	if h != _held and DBG: print("[scaled453] find pins %s t=%.2f" % ["held" if h else "back", Time.get_ticks_msec() / 1000.0])
	_held = h
	return h
static var _held := false
static var DBG := OS.get_cmdline_user_args().has("--scaled453-dbg")
