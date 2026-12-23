extends RefCounted
## g961 (2026-12-23, PC only, `--no-g961` = off): the junkyard's wall dressing (look68: vents, fuse boxes, riveted patches, seams, rust
## runs, dirt at the foot) lies on the walls one sees. look68 finds walls with rays, and a scrap heap, a hull or a tank has plain boxes
## for colliders, so the pieces hung in front of the drawn metal or beside it. They are held back and put up by market547's `Fit`, as
## look46's on the terrace are: stains bent over what is behind them, stiff pieces moved and tilted onto it, none where nothing is drawn.
## Same random draws; none of these pieces has a collider. `--g961-log` names each piece and where it went.
const M547 := preload("res://scripts/level/trim530/market547.gd")
static var ON: bool = preload("res://scripts/device.gd").tier() == "pc" and not OS.get_cmdline_user_args().has("--no-g961")
static var LOG: bool = OS.get_cmdline_user_args().has("--g961-log")

static func begin() -> void:
	if ON: M547.begin()

## what look68 adds from here to let_go() is one piece on the wall T; `at`: the places where it touches the wall (none: a stain)
static func hold(tag: String, T: Transform3D, at: Array) -> void:
	if not ON: return
	M547.hold(T, at, true)
	if M547._job != null: M547._job["tag"] = tag

static func let_go() -> void:
	if ON: M547.let_go()

static func end(L: Node3D, root: Node3D, areas: Array) -> void:
	if ON: M547.end(L, root, areas, "res://scripts/level/look68/look68.gd")

## the four corners of a piece `w` wide and `h` high round (x, y)
static func box(x: float, y: float, w: float, h: float) -> Array:
	return [Vector2(x, y), Vector2(x - w / 2, y - h / 2), Vector2(x + w / 2, y - h / 2), Vector2(x - w / 2, y + h / 2), Vector2(x + w / 2, y + h / 2)]
