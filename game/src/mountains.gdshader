shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

#include "res://src/sculpture.gdshaderinc"
#include "res://src/horizon.gdshaderinc"
#include "res://src/detail.gdshaderinc"
#include "res://src/grain.gdshaderinc"

uniform vec3 tower : source_color = vec3(0.72, 0.64, 0.52);
uniform vec3 fir : source_color = vec3(0.10, 0.27, 0.16);
// The lanterns' own glow.
uniform vec3 lamp : source_color;
global uniform float window_night;
varying vec3 world_normal;
varying vec3 wp;

void vertex() {
	world_normal = NORMAL;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize(world_normal);
	float height = COLOR.r;
	// The second, finer read breaks the contours an 8-bit texture leaves where a few texels cover a hillside.
	float fine = texture(detail, wp.xz * 0.043).r - 0.5;
	float patches = texture(detail, wp.xz * 0.0045).r + fine * 0.3;
	// Cloud lies on the fells alone: the garden keeps its sun.
	float cloud = smoothstep(0.36, 0.62, texture(detail, wp.xz * 0.0007).r + fine * 0.12);
	vec3 ground = fell_ground(smoothstep(0.35, 0.75, patches + height * 0.25) * (1.0 - COLOR.g), smoothstep(0.3, 0.6, n.y + (patches - 0.5) * 0.5));
	ground = COLOR.b > 0.75 ? tower * (0.75 + patches * 0.5) : COLOR.b > 0.25 ? seasoned(fir, season_foliage) : ground;
	float facing = max(dot(n, sun_toward) * 0.8 + 0.2, 0.0);
	vec3 lit = (SCULPTED ? SCULPTURE : ground) * (sun_light * facing * mix(0.35, 1.0, cloud) + far_sky());
	// A window: dark by day, lit by night.
	lit = mix(lamp * window_night, lit, COLOR.a);
	// Valley mist: the air is thickest low down.
	float air = mix(COLOR.g + (1.0 - COLOR.g) * 0.45 * exp(-height * 9.0), 1.0, fog_veil);
	vec3 to = normalize(wp - CAMERA_POSITION_WORLD);
	ALBEDO = mix(lit, mix(far_air(to), sky_haze, fog_veil), air) + late_light(facing) + grain(to);
}
