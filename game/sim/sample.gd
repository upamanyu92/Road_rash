# Where a point on the centre-line is and which way the road faces there. Doubles, not Vector3 (which is 32-bit).
class_name TrackSample

var x := 0.0
var y := 0.0
var z := 0.0
var tx := 0.0      # tangent
var ty := 0.0
var tz := 0.0
var rx := 0.0      # right (+x on the road), banked
var ry := 0.0
var rz := 0.0
var ux := 0.0      # up
var uy := 0.0
var uz := 0.0
var curv := 0.0


func pos(off := 0.0) -> Vector3:
	return Vector3(x + rx * off, y + ry * off, z + rz * off)


func fwd() -> Vector3:
	return Vector3(tx, ty, tz)


func right() -> Vector3:
	return Vector3(rx, ry, rz)


func up() -> Vector3:
	return Vector3(ux, uy, uz)
