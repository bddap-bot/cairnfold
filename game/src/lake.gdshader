shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

#include "res://src/sculpture.gdshaderinc"
#include "res://src/horizon.gdshaderinc"
#include "res://src/detail.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.08, 0.27, 0.34);
// Mountains.ridge_image: each range's ridge over the water, nearest in r, round the circle.
uniform sampler2D ridges : filter_linear, repeat_enable;
uniform float level;
uniform vec3 radii;
uniform float top;
uniform vec3 haze;

varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// x: how far along the level ray the circle lies; y: the ridge's height there.
vec2 ridge_ahead(vec2 p, vec2 d, float radius, vec3 range) {
	float b = dot(p, d);
	float t = -b + sqrt(max(b * b - dot(p, p) + radius * radius, 0.0));
	vec2 q = p + d * t;
	float h = dot(texture(ridges, vec2(atan(q.y, q.x) / TAU + 0.5 / float(textureSize(ridges, 0).x), 0.5)).rgb, range) * top;
	return vec2(t, h);
}

void fragment() {
	vec3 to_eye = CAMERA_POSITION_WORLD - wp;
	float dist = length(to_eye);
	vec3 v = to_eye / dist;
	vec2 s = wp.xz;
	vec2 swell = vec2(sin(s.x * 0.23 + s.y * 0.07 + TIME * 0.8) + 0.6 * sin(s.y * 0.41 - TIME * 0.6),
		cos(s.y * 0.19 - s.x * 0.05 + TIME * 0.7) + 0.6 * cos(s.x * 0.37 + TIME * 0.5)) * 0.02;
	// Small ripples over the swell, gone where they would be finer than a pixel.
	vec2 ripple = vec2(texture(detail, s * 0.061 + TIME * vec2(0.008, 0.005)).r, texture(detail, s.yx * 0.053 - TIME * vec2(0.006, 0.009)).r) - 0.5;
	swell += ripple * 0.16 * exp(-dist * 0.004);
	vec3 n = normalize(vec3(swell.x, 1.0, swell.y));
	vec3 r = reflect(-v, n);
	float fresnel = 0.02 + 0.98 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);

	vec2 d = normalize(r.xz + vec2(1e-5));
	float climb = r.y / max(length(r.xz), 1e-4);
	vec3 light = sun_light * 0.45 + far_sky();
	vec3 fells = fell_ground(0.3, 0.7) * light;
	vec3 air = far_air(vec3(d.x, 0.0, d.y));
	// The slopes ahead face back over the water.
	vec3 late = late_light(max(dot(vec3(-d.x, 0.0, -d.y), sun_toward) * 0.8 + 0.2, 0.0));
	vec3 seen = mix(sky_horizon, sky_zenith, pow(clamp(r.y, 0.0, 1.0), 0.55));
	for (int k = 2; k >= 0; k--) {
		vec2 ahead = ridge_ahead(s, d, radii[k], vec3(float(k == 0), float(k == 1), float(k == 2)));
		// A ruffled lake mirrors a ridge as a soft edge, not a line.
		seen = mix(seen, mix(fells, air, haze[k]) + late, smoothstep(0.07, -0.07, climb - ahead.y / ahead.x));
	}

	vec3 body = (SCULPTED ? SCULPTURE : deep) * (sun_light * max(sun_toward.y, 0.0) * 0.5 + mix(sky_horizon, sky_zenith, 0.6) * sky_ambient * 0.6);
	float gloss = SCULPTED ? 0.0 : 1.0;
	vec3 col = mix(body, seen * 0.85, fresnel * gloss);
	col += sun_light * pow(max(dot(r, sun_toward), 0.0), 400.0) * 3.0 * gloss;
	ALBEDO = mix(col, mix(far_air(-v), sky_haze, fog_veil), mix(0.3 * smoothstep(0.0, radii.x - 300.0, dist), 1.0, fog_veil));
}
