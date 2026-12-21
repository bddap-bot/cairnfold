class_name HandShape
extends RefCounted

## Joints in `XRHandTracker.HandJoint` order, one space; made from gestures too, so the driver and tests share a
## headset's reading. A gesture: a pinch named by its finger (TIPS keys), "fist", or "" for none.

const PALM := 0
const WRIST := 1
const THUMB_TIP := 5
const MIDDLE_KNUCKLE := 12
const TIPS := {"index": 10, "middle": 15, "ring": 20, "little": 25}
const JOINTS := 26
## These four in hand lengths (wrist to middle knuckle); each _OPEN is the release threshold.
const PINCH := 0.2
const PINCH_OPEN := 0.4
const FIST := 0.5
const FIST_OPEN := 0.65
## Per finger, thumb to little: joints from palm to tip, and the summed bend that counts as closed.
const CHAINS := [[2, 3, 4, 5], [6, 7, 8, 9, 10], [11, 12, 13, 14, 15], [16, 17, 18, 19, 20], [21, 22, 23, 24, 25]]
const CLOSED := [PI * 0.5, PI * 1.3, PI * 1.3, PI * 1.3, PI * 1.3]


## World-space axis endpoints with radius in w. Empty leaves that side's descriptor colliders in place.
## The automatic palm spans the knuckles. Each finger starts at the intermediate joint and runs to the
## measured tip, with the automatic radius from the intermediate-to-distal length (Avatar Workshop, model.md).
static func capsules(joints: Array) -> PackedVector4Array:
	var out := PackedVector4Array()
	if joints.is_empty():
		return out
	var wrist: Vector3 = joints[WRIST].origin
	var mid := Vector3.ZERO
	for tip: int in TIPS.values():
		mid += joints[tip - 3].origin
	mid /= TIPS.size()
	var centre := wrist.lerp(mid, 0.85)
	var radius := wrist.distance_to(mid) * 0.25
	var across: Vector3 = (joints[TIPS.little - 3].origin - joints[TIPS.index - 3].origin).normalized() * radius
	_append(out, centre - across, centre + across, radius)
	for tip: int in TIPS.values():
		var start: Vector3 = joints[tip - 2].origin
		_append(out, start, joints[tip].origin, start.distance_to(joints[tip - 1].origin) * 0.4)
	return out


## For grip queries a controller reaches from a single point. Its pushes use the descriptor in the core.
static func grip_shape(controller: Vector3, tracked: PackedVector4Array) -> PackedVector4Array:
	if not tracked.is_empty():
		return tracked
	var out := PackedVector4Array()
	_append(out, controller, controller, 0.0)
	return out


static func _append(out: PackedVector4Array, a: Vector3, b: Vector3, radius: float) -> void:
	out.append(Vector4(a.x, a.y, a.z, radius))
	out.append(Vector4(b.x, b.y, b.z, radius))


static func point(shape: PackedVector4Array, index: int) -> Vector3:
	var v := shape[index]
	return Vector3(v.x, v.y, v.z)


static func valid_capsules(shape: PackedVector4Array, palm: Vector3) -> bool:
	if shape.is_empty():
		return true
	if shape.size() != 2 * (1 + TIPS.size()):
		return false
	for i in shape.size():
		var v := shape[i]
		if not v.is_finite() or v.w < 0.0 or v.w > 0.05 * Rig.FITS.y or v.w != shape[i & ~1].w or point(shape, i).distance_to(palm) > Rig.FITS.y * 0.3:
			return false
	return true


static func curls(joints: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for f in 5:
		var chain: Array = CHAINS[f]
		var bend := 0.0
		for i in range(1, chain.size() - 1):
			var into: Vector3 = joints[chain[i]].origin - joints[chain[i - 1]].origin
			var on: Vector3 = joints[chain[i + 1]].origin - joints[chain[i]].origin
			bend += into.angle_to(on)
		out.append(clampf(bend / CLOSED[f], 0.0, 1.0))
	return out


static func read(joints: Array, held: String) -> String:
	var l: float = joints[WRIST].origin.distance_to(joints[MIDDLE_KNUCKLE].origin)
	if l < 1e-3:
		return ""
	var curl := 0.0
	for f in ["middle", "ring", "little"]:
		curl = maxf(curl, joints[TIPS[f]].origin.distance_to(joints[PALM].origin) / l)
	if curl < (FIST_OPEN if held == "fist" else FIST):
		return "fist"
	if TIPS.has(held) and _gap(joints, held) / l < PINCH_OPEN:
		return held
	var best := ""
	var nearest := PINCH
	for f in TIPS:
		var g := _gap(joints, f) / l
		if g < nearest:
			best = f
			nearest = g
	return best


static func _gap(joints: Array, finger: String) -> float:
	return joints[THUMB_TIP].origin.distance_to(joints[TIPS[finger]].origin)


## In `palm`'s space: fingers -z, back of the hand +y.
static func make(palm: Transform3D, left: bool, gesture: String) -> Array[Transform3D]:
	var at := {
		WRIST: Vector3(0, 0, 0.045), MIDDLE_KNUCKLE: Vector3(0, 0, -0.045), THUMB_TIP: Vector3(-0.075, -0.01, -0.04),
		TIPS.index: Vector3(-0.025, 0, -0.125), TIPS.middle: Vector3(0, 0, -0.135), TIPS.ring: Vector3(0.02, 0, -0.125),
		TIPS.little: Vector3(0.04, 0, -0.105),
	}
	if gesture == "fist":
		for f in TIPS:
			var tip: Vector3 = at[TIPS[f]]
			at[TIPS[f]] = Vector3(tip.x * 0.5, -0.025, -0.01)
		at[THUMB_TIP] = Vector3(-0.02, -0.035, -0.02)
	elif TIPS.has(gesture):
		var meet := Vector3(at[TIPS[gesture]].x * 0.5 - 0.03, -0.035, -0.07)
		at[TIPS[gesture]] = meet
		at[THUMB_TIP] = meet + Vector3(0, 0, 0.005)
	var out: Array[Transform3D] = []
	for j in JOINTS:
		var p: Vector3 = at.get(j, Vector3.ZERO)
		if left:
			p.x = -p.x
		out.append(Transform3D(palm.basis, palm * p))
	return out


## A `Hand.FLICKS` input: the little pinch, palm moved `push` of `Hand.STICK_REACH` that way off `facing`'s flat forward.
static func pressing(frame: Transform3D, left: bool, input: String, facing: Basis, push := 1.0) -> Array[Transform3D]:
	if not Hand.FLICKS.has(input):
		var g: Variant = Controls.HAND.find_key(input)
		return make(frame, left, g if g != null else "")
	var right := Vector3(facing.x.x, 0.0, facing.x.z).normalized()
	var way: Vector2 = Hand.FLICKS[input]
	var moved := (right * way.x + Vector3.UP.cross(right) * way.y) * Hand.STICK_REACH * push
	return make(Transform3D(frame.basis, frame.origin + moved), left, "little")


## Bits from thumb to little. A relaxed, partly curled hand releases the gesture.
static func gesture(fingers: PackedFloat32Array, start: int) -> int:
	var closed := 0
	for i in 5:
		if fingers[start + i] > 0.55:
			closed |= 1 << i
		elif fingers[start + i] > 0.35:
			return 0
	match closed:
		31: return 1
		0: return 2
		29: return 3
		25, 24: return 4
		13, 12: return 5
		28: return 6
		30: return 7
	return 0
