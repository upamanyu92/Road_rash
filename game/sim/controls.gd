# One frame of control state. input/ fills it from touch, tilt, pad and keyboard; tests and the benchmark fill it themselves.
class_name Controls
extends RefCounted

var steer := 0.0
var throttle := 0.0
var brake := 0.0
var nitro := false
