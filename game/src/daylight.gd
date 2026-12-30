class_name Daylight
extends RefCounted

## Time: 0 and 1 midnight, 0.25 sunrise, 0.5 noon, 0.75 sunset. The sun rises left of the starting view and sets on its
## right, so the meadow stays backlit; the moon rides MOON_LAG behind, set soon after midnight, so pre-dawn is dark.

## How far the arc leans from straight overhead toward the front; the noon sun stands 90° less this high.
const TILT := deg_to_rad(40.0)
## The arc turned about the vertical so the default hour's sun stands where the meadow was tuned under it.
const YAW := deg_to_rad(-25.5)
const RISE := Vector3(-cos(YAW), 0.0, sin(YAW))
const ARC_UP := Vector3(-sin(TILT) * sin(YAW), cos(TILT), -sin(TILT) * cos(YAW))
const DEFAULT := 0.3805
const MOON_LAG := deg_to_rad(100.0)
## The sun's elevation where light passes to the moon: the sun is dark there and the moon not yet lit, so it is unseen.
const HANDOVER := -8.0
## The sun's elevation by which the night is dark enough for moonlight to take the garden whole.
const NIGHT := -18.0
## The moon's elevations between which it rises from lighting nothing to lighting the garden whole.
const MOONRISE := Vector2(-2.0, 12.0)
## The sun's elevations between which a room's windows come on, from dark to glowing whole.
const LIT := Vector2(6.0, -4.0)
## A night past HANDOVER with the moon risen less than this share of MOONRISE is moonless.
const MOONLESS := 0.3
## The sun's evening elevation, sky still glowing, where a garden kept moonless starts again.
const DUSK := -1.0
## The sun's elevations over which day turns to night: wildlife rests and the crickets start up.
const NIGHTFALL := Vector2(4.0, -6.0)
## How near the sun or moon, in degrees, a pointing hand takes the sky by it, under the ground too.
const REACH := 7.0

## `at`: sun elevation in degrees; `sun`: the colour of whichever of sun and moon lights the garden; `moon`: the
## moon's own glow.
## Below the horizon the keys are a night with no moon up; MOONLIT is what a risen moon lifts it to.
const KEYS := [
	{"at": -40.0, "sun": Color(0.6, 0.72, 1.0), "energy": 0.0, "zenith": Color(0.008, 0.012, 0.03), "horizon": Color(0.022, 0.028, 0.05), "glow": Color(0.0, 0.0, 0.0), "fog": Color(0.02, 0.025, 0.04), "clouds": Color(0.04, 0.045, 0.07), "ambient": 0.5, "moon": Color(0.62, 0.68, 0.85), "stars": 1.0, "exposure": 1.2, "saturation": 0.7},
	{"at": NIGHT, "sun": Color(0.58, 0.68, 0.98), "energy": 0.0, "zenith": Color(0.012, 0.018, 0.045), "horizon": Color(0.03, 0.038, 0.065), "glow": Color(0.0, 0.0, 0.0), "fog": Color(0.028, 0.034, 0.055), "clouds": Color(0.055, 0.06, 0.09), "ambient": 0.6, "moon": Color(0.6, 0.64, 0.8), "stars": 0.8, "exposure": 1.2, "saturation": 0.75},
	{"at": HANDOVER, "sun": Color(0.4, 0.45, 0.7), "energy": 0.0, "zenith": Color(0.15, 0.21, 0.42), "horizon": Color(0.54, 0.44, 0.56), "glow": Color(0.7, 0.36, 0.36), "fog": Color(0.34, 0.32, 0.5), "clouds": Color(0.42, 0.38, 0.54), "ambient": 4.6, "moon": Color(0.55, 0.52, 0.62), "stars": 0.25, "exposure": 1.4, "saturation": 1.2},
	{"at": -1.0, "sun": Color(1.0, 0.46, 0.24), "energy": 0.25, "zenith": Color(0.24, 0.32, 0.62), "horizon": Color(0.98, 0.66, 0.54), "glow": Color(1.0, 0.48, 0.24), "fog": Color(0.74, 0.58, 0.62), "clouds": Color(1.0, 0.68, 0.58), "ambient": 2.3, "moon": Color(0.45, 0.4, 0.45), "stars": 0.0, "exposure": 1.12, "saturation": 1.12},
	{"at": 5.0, "sun": Color(1.0, 0.66, 0.36), "energy": 1.5, "zenith": Color(0.26, 0.42, 0.76), "horizon": Color(1.0, 0.82, 0.62), "glow": Color(1.0, 0.58, 0.26), "fog": Color(0.86, 0.76, 0.7), "clouds": Color(1.0, 0.84, 0.7), "ambient": 1.2, "moon": Color(0.0, 0.0, 0.0), "stars": 0.0, "exposure": 1.05, "saturation": 1.14},
	{"at": 14.0, "sun": Color(1.0, 0.84, 0.6), "energy": 1.55, "zenith": Color(0.24, 0.46, 0.83), "horizon": Color(0.9, 0.89, 0.84), "glow": Color(1.0, 0.74, 0.44), "fog": Color(0.76, 0.84, 0.9), "clouds": Color(1.0, 0.97, 0.92), "ambient": 0.9, "moon": Color(0.0, 0.0, 0.0), "stars": 0.0, "exposure": 1.05, "saturation": 1.14},
	{"at": 34.0, "sun": Color(1.0, 0.93, 0.8), "energy": 1.7, "zenith": Color(0.22, 0.47, 0.86), "horizon": Color(0.8, 0.89, 0.94), "glow": Color(1.0, 0.82, 0.55), "fog": Color(0.7, 0.83, 0.94), "clouds": Color(1.0, 1.0, 1.0), "ambient": 0.82, "moon": Color(0.0, 0.0, 0.0), "stars": 0.0, "exposure": 1.05, "saturation": 1.14},
	{"at": 50.0, "sun": Color(1.0, 0.96, 0.88), "energy": 1.8, "zenith": Color(0.2, 0.46, 0.88), "horizon": Color(0.78, 0.89, 0.96), "glow": Color(1.0, 0.86, 0.65), "fog": Color(0.7, 0.84, 0.95), "clouds": Color(1.0, 1.0, 1.0), "ambient": 0.85, "moon": Color(0.0, 0.0, 0.0), "stars": 0.0, "exposure": 1.05, "saturation": 1.14},
]

const MOONLIT := {"sun": Color(0.62, 0.74, 1.0), "energy": 0.62, "zenith": Color(0.045, 0.085, 0.21), "horizon": Color(0.14, 0.21, 0.36), "fog": Color(0.11, 0.17, 0.3), "clouds": Color(0.24, 0.3, 0.44), "ambient": 3.1, "exposure": 1.5, "saturation": 0.85}


static func angle(time: float) -> float:
	return (time - 0.25) * TAU


static func _on_arc(a: float) -> Vector3:
	return RISE * cos(a) + ARC_UP * sin(a)


static func toward_sun(time: float) -> Vector3:
	return _on_arc(angle(time))


static func toward_moon(time: float) -> Vector3:
	return _on_arc(angle(time) - MOON_LAG)


static func elevation(time: float) -> float:
	return rad_to_deg(asin(toward_sun(time).y))


static func night(elevation_deg: float) -> float:
	return smoothstep(NIGHTFALL.x, NIGHTFALL.y, elevation_deg)


static func moon_elevation(time: float) -> float:
	return rad_to_deg(asin(toward_moon(time).y))


static func moonlit(time: float) -> float:
	return smoothstep(HANDOVER, NIGHT, elevation(time)) * _moonrise(time)


static func _moonrise(time: float) -> float:
	return smoothstep(MOONRISE.x, MOONRISE.y, moon_elevation(time))


static func lit(time: float) -> float:
	return smoothstep(LIT.x, LIT.y, elevation(time))


static func toward_light(time: float) -> Vector3:
	return toward_sun(time) if elevation(time) > HANDOVER else toward_moon(time)


## How far round the arc's axis `dir` stands, on the same scale as `angle`: the sky turns by its change.
static func turn_of(dir: Vector3) -> float:
	return atan2(dir.dot(ARC_UP), dir.dot(RISE))


static func aims_at_body(dir: Vector3, time: float) -> bool:
	var d := dir.normalized()
	return maxf(d.dot(toward_sun(time)), d.dot(toward_moon(time))) > cos(deg_to_rad(REACH))


static func time_at(a: float) -> float:
	return fposmod(a / TAU + 0.25, 1.0)


static func sun_at(degrees: float, rising: bool) -> float:
	var lo := 0.0 if rising else 1.0
	var hi := 0.5
	for i in 30:
		var mid := (lo + hi) * 0.5
		if elevation(mid) < degrees:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5


static func moonless(time: float) -> bool:
	return elevation(time) < HANDOVER and _moonrise(time) < MOONLESS


static func light(time: float) -> Dictionary:
	var e := elevation(time)
	var hi := 1
	while hi < KEYS.size() - 1 and KEYS[hi].at < e:
		hi += 1
	var a: Dictionary = KEYS[hi - 1]
	var b: Dictionary = KEYS[hi]
	var k := smoothstep(a.at, b.at, e)
	var out := {}
	for key in a:
		if key != "at":
			out[key] = lerp(a[key], b[key], k)
	var m := moonlit(time)
	for key in MOONLIT:
		out[key] = lerp(out[key], MOONLIT[key], m)
	return out
