extends RefCounted
## fix499 (`--no-fix499` = off): the washing, roof fans and high clouds (atmos495/496), the shop goods that swing when pushed (react495)
## and the bird flocks (atmos495, air150) are posed in _process, but physics interpolation was left on for them. The engine then warned
## "MultiMesh interpolation is being triggered from outside physics process", kept two extra copies of each list and blended every
## pose from the tick before, so above the tick rate (120 a second) the flocks moved in uneven steps. Off for these, like traffic.gd's.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-fix499")

## a node (and what hangs under it) posed in _process
static func drawn(n: Node) -> void:
	if ON and n: n.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

## a MultiMesh written in _process whose node belongs to someone else
static func drawn_mm(mm: MultiMesh) -> void:
	if ON and mm: RenderingServer.multimesh_set_physics_interpolated(mm.get_rid(), false)
