#include "res://src/daylight.gdshaderinc"

#include "res://src/palette.gdshaderinc"

uniform vec3 fell : source_color = vec3(0.36, 0.47, 0.20);
uniform vec3 bracken : source_color = vec3(0.47, 0.45, 0.21);

// Far air takes the sky's own colour, warmed toward the sun: distance reads as light, not as grey.
vec3 far_air(vec3 to) {
	float sunward = max(dot(to, sun_toward), 0.0);
	vec3 air = mix(sky_haze, mix(sky_haze, sky_zenith, 0.6), 1.0 - sunward * sunward * 0.7);
	return air + sun_light * 0.16 * sunward * sunward * sunward;
}

// The last and first sun colours whole slopes, through any air. A moon's light, bluer than it is red, does not.
vec3 late_light(float facing) {
	float low = smoothstep(0.42, 0.12, sun_toward.y) * clamp((sun_light.r - sun_light.b) * 2.0, 0.0, 1.0);
	return sun_light * facing * facing * low * 0.13 * (1.0 - fog_veil);
}

// The sky's light on what stands past the garden. Dusk raises the garden's own share past the sky's, for the eye to see its
// ground by; the far fells, and pale stone among them, would glow in that.
vec3 far_sky() {
	return mix(sky_horizon, sky_zenith, 0.5) * min(sky_ambient * 0.6, 1.9);
}

vec3 fell_ground(float brackened, float snowed) {
	return mix(seasoned(mix(fell, bracken, brackened), season_foliage), SNOW, season_winter * snowed);
}
