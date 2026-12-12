extends RefCounted
## phys303 query meter (measuring builds only). tools/phys303_instrument.py rewrites every
## `<world>.direct_space_state` in a COPY of the project to `Q.w(<world>.direct_space_state, "file:line")` and drops the
## `: PhysicsDirectSpaceState3D` annotations, so each query is counted and timed by the line that made it.
## Never used by the shipped game.
static var stats := {}          # "file:line kind" -> [count, usec]
static var _S = load("res://scripts/level/phys303/phys303_q.gd")

var s: PhysicsDirectSpaceState3D
var at := ""

static func w(space: PhysicsDirectSpaceState3D, where: String):
	var q = _S.new()
	q.s = space; q.at = where
	return q

func _book(kind: String, t0: int) -> void:
	var k := at + " " + kind
	var e: Array = stats.get(k, [0, 0])
	e[0] += 1; e[1] += Time.get_ticks_usec() - t0
	stats[k] = e

func intersect_ray(p: PhysicsRayQueryParameters3D) -> Dictionary:
	var t0 := Time.get_ticks_usec(); var r := s.intersect_ray(p); _book("ray", t0); return r
func intersect_shape(p: PhysicsShapeQueryParameters3D, m := 32) -> Array[Dictionary]:
	var t0 := Time.get_ticks_usec(); var r := s.intersect_shape(p, m); _book("shape", t0); return r
func intersect_point(p: PhysicsPointQueryParameters3D, m := 32) -> Array[Dictionary]:
	var t0 := Time.get_ticks_usec(); var r := s.intersect_point(p, m); _book("point", t0); return r
func cast_motion(p: PhysicsShapeQueryParameters3D) -> PackedFloat32Array:
	var t0 := Time.get_ticks_usec(); var r := s.cast_motion(p); _book("motion", t0); return r
func collide_shape(p: PhysicsShapeQueryParameters3D, m := 32) -> Array[Vector3]:
	var t0 := Time.get_ticks_usec(); var r := s.collide_shape(p, m); _book("collide", t0); return r
func get_rest_info(p: PhysicsShapeQueryParameters3D) -> Dictionary:
	var t0 := Time.get_ticks_usec(); var r := s.get_rest_info(p); _book("rest", t0); return r
