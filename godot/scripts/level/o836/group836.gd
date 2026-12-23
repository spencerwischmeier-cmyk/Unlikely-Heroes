extends RefCounted
## o836: things of one script that move for the eye only (no collider, no sound). `todo` is what has to be placed this tick:
## all that can be in the picture, and now and then one of the others in turn. The others are only asked again when the view
## has turned TURN or moved MOVE since.
const V := preload("res://scripts/level/o836/view836.gd")
const TURN := 0.9925       # cos 7 degrees
const MOVE := 3.0          # m
const DRIFT := 12.0        # m a thing goes between two of its turns, and MOVE
const REST := 3            # ticks between two turns

class Rest extends RefCounted:
	var node: Node3D
	var own                    # what the owner keeps about it
	var r := 1.0               # m from the node's origin to its farthest corner
	var at := Vector3.ZERO     # where it was last put
	var asleep := false
	var woke := false          # it comes back this tick
	var last := 0.0            # the group's clock when it was last put

var items: Array[Rest] = []
var todo: Array[Rest] = []
var clock := 0.0
var _i := 0
var _n := 0
var _extra := false            # the last of `todo` is the one whose turn it was
var _eye0 := Vector3.INF
var _fwd0 := Vector3.ZERO
var _had := false

func tick(dt: float) -> void:
	clock += dt
	if _extra: todo.pop_back(); _extra = false
	if Engine.get_process_frames() != V._frame: V.look()
	if V._cam != _had or V._fwd.dot(_fwd0) < TURN or V._eye.distance_squared_to(_eye0) > MOVE * MOVE:
		_had = V._cam; _fwd0 = V._fwd; _eye0 = V._eye
		_sort()
		return
	_n += 1
	if _n % REST != 0 or items.is_empty(): return
	_i = (_i + 1) % items.size()
	var e := items[_i]
	var up := V.shows(e.at, e.r + DRIFT)
	if up and not e.asleep: return
	if up: e.asleep = false; e.woke = true
	elif not e.asleep: e.asleep = true; todo.erase(e)
	todo.append(e)
	_extra = e.asleep

## all of them, in one go (the sums of view836.gd's shows, written out: a call costs more than they do)
func _sort() -> void:
	todo.clear()
	var eye := V._eye; var fwd := V._fwd; var c := V._c; var s := V._s; var sun := V._sun; var far := V._sun_far; var cam := V._cam
	for e in items:
		var p := e.at; var r := e.r + DRIFT
		var v := p - eye
		var l2 := v.length_squared(); var ax := v.dot(fwd)
		var up := not cam or l2 <= r * r or sqrt(maxf(l2 - ax * ax, 0.0)) * c - ax * s < r + V.SLACK * sqrt(l2)
		if not up and sun != Vector3.ZERO:
			var reach := far + r + maxf(p.y + r - V.LOW, 0.0) / -sun.y      # (farther off, its shadow is not drawn)
			if l2 < reach * reach: up = V.shows(p, r)
		if up:
			if e.asleep: e.woke = true
			todo.append(e)
		e.asleep = not up

## after it was placed
func put(e: Rest) -> void:
	e.last = clock
	e.at = e.node.global_position
	if e.woke: e.woke = false; e.node.reset_physics_interpolation()

static func rest_of(node: Node3D, own) -> Rest:
	var e := Rest.new()
	e.node = node; e.own = own
	e.at = node.global_position
	for v: VisualInstance3D in node.find_children("*", "VisualInstance3D", true, false):
		var b := v.global_transform * v.get_aabb()
		for i in 8: e.r = maxf(e.r, b.get_endpoint(i).distance_to(e.at))
	return e
