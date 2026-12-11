extends RefCounted
## ride276: riding things in level 1 (the movers built by level_skyharbor.moving_platform: causeway slider, yard pallet,
## cargo lift, junkyard lookout, mast lift; and the conveyor decks). Found with ride276_probe.gd (`--ride276-probe`),
## which rides each one like a player. `--no-ride276` puts everything back as it was.
##   CARRY    A jump from a moving deck lost the deck's speed in the air: Godot adds the platform's velocity on take-off
##            (platform_on_leave ADD_VELOCITY), but the player's air control then pulled the horizontal speed back toward
##            the stick (at rest: toward zero) at 2.5/s, so Vesk drifted back off the deck. On the cargo lift (8.6 m/s) a
##            jump landed 2.2 m back and a double jump fell off the lift; on the pallet and lookout 0.8-1.5 m back.
##            Now the deck's horizontal speed at take-off is the frame air control works in (player.gd subtracts it
##            before air control and adds it back after); landing on a moving deck takes its speed off again, so he
##            doesn't skid forward over it. Landing on still ground keeps the momentum as before.
##   CAMERA   On the mast lift the camera's height follow (cam_y and the pivot, 3.5-16/s) lagged the lift by most of a
##            metre: going up the lens dipped under the lift deck (in a solid 5 frames, under the deck 11, looking
##            through it 27 of 540). The rig now moves its height with the deck Vesk stands on before it eases.
##   SLIDER   The causeway slider's deck sits flush in the haul span walkway built over its old gap (w_routes.gd
##            yard_approach_span, top y 0 like the deck), so standing on it Vesk was held by the walkway on some frames
##            and by the deck on others: carried a little, then left behind as the deck slid on under him. The deck
##            now rides 4 cm proud of the walkway, so standing on it always rides it (and the two tops no longer fight).

static var off: bool = OS.get_cmdline_user_args().has("--no-ride276")

# ---------------------------------------------------------------- CARRY
static var _carry := Vector3.ZERO     # the deck's horizontal speed at take-off (world)
static var _deck_v := Vector3.ZERO    # the deck's velocity under Vesk last grounded frame

## the frame air control works in (player.gd: velocity -= carry before air control, += after)
static func carry(_p: CharacterBody3D) -> Vector3:
	return Vector3.ZERO if off else _carry

## after move_and_slide: keep track of the deck under him; on take-off its speed becomes the carry, on landing on a
## moving deck its speed comes off the velocity again (the platform motion is added by the engine from then on)
static var _was_floor := false
## (`grounded` is already false on a jump's take-off frame, so the floor state is kept here, not taken from player.gd)
static func after_move(p: CharacterBody3D, _was_grounded: bool) -> void:
	if off: return
	var was := _was_floor
	_was_floor = p.is_on_floor()
	if p.is_on_floor():
		var pv := p.get_platform_velocity()
		if not was and Vector2(pv.x, pv.z).length() > 0.3:
			p.velocity.x -= pv.x; p.velocity.z -= pv.z
		_deck_v = pv; _carry = Vector3.ZERO
	elif was:
		_carry = Vector3(_deck_v.x, 0, _deck_v.z) if Vector2(_deck_v.x, _deck_v.z).length() > 0.5 else Vector3.ZERO
		_deck_v = Vector3.ZERO
	if p.get("riding") == true or p.get("swing_hook") != null: _carry = Vector3.ZERO

# ---------------------------------------------------------------- CAMERA
## metres the deck under a grounded Vesk rises (or sinks) this frame, for the camera's height follow
static func deck_dy(p: Node, dt: float) -> float:
	if off or p == null or not (p is CharacterBody3D) or not (p as CharacterBody3D).is_on_floor(): return 0.0
	return (p as CharacterBody3D).get_platform_velocity().y * dt

# ---------------------------------------------------------------- SLIDER
## (built late, after the areas have spread): the causeway slider is the mover with no id
static func apply(L) -> void:
	if off or not ("movers" in L): return
	for m in L.movers:
		if str(m.id) == "" and absf((m.a as Vector3).y - (m.b as Vector3).y) < 0.01:
			m.a = (m.a as Vector3) + Vector3(0, 0.04, 0); m.b = (m.b as Vector3) + Vector3(0, 0.04, 0)
			(m.body as Node3D).position += Vector3(0, 0.04, 0)
