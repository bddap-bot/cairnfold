shader_type sky;
#include "res://src/grain.gdshaderinc"

uniform vec3 zenith : source_color = vec3(0.30, 0.52, 0.85);
uniform vec3 horizon : source_color = vec3(0.86, 0.88, 0.84);
// Never seen, only read: the light a sunlit meadow throws up into every shaded wall.
uniform vec3 ground_tint : source_color = vec3(0.90, 0.78, 0.50);
uniform vec3 sun_glow : source_color = vec3(1.0, 0.82, 0.55);
uniform sampler2D billows : filter_linear_mipmap, repeat_enable;
uniform sampler2D puffs : filter_linear_mipmap, repeat_enable;
uniform float cloud_cover = 0.52;
uniform vec3 cloud_light : source_color = vec3(1.0);
// The light does not drive the sky (Look), and the discs are drawn apart from it.
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_dir = vec3(0.0, -1.0, 0.0);
uniform vec3 light_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_glow : source_color = vec3(0.0);
uniform float stars = 0.0;
global uniform float fog_veil;
global uniform vec3 sky_haze;

vec3 star_field(vec3 d) {
	vec3 s = d * 150.0;
	vec3 cell = floor(s);
	float h = fract(sin(dot(cell, vec3(127.1, 311.7, 74.7))) * 43758.5453);
	vec3 at = vec3(fract(h * 17.0), fract(h * 131.0), fract(h * 1031.0)) * 0.5 + 0.25;
	float lit = smoothstep(0.975, 1.0, h);
	vec3 tint = mix(vec3(0.72, 0.82, 1.0), vec3(1.0, 0.88, 0.72), fract(h * 43.0));
	return tint * lit * (1.0 - smoothstep(0.0, 0.32, length(fract(s) - at))) * (0.4 + 0.6 * fract(h * 7.0));
}

float heap(vec2 uv) {
	return texture(billows, uv * 0.3 + 0.13).r * 0.68 + texture(puffs, uv * 0.9).r * 0.32;
}

void sky() {
	vec3 d = EYEDIR;
	float up = clamp(d.y, 0.0, 1.0);
	float sd = max(dot(d, sun_dir), 0.0);
	float md = max(dot(d, moon_dir), 0.0);
	float climb = pow(up, 0.5);
	// Gold and blue mixed are grey: where they meet the air is brighter than either.
	vec3 col = mix(horizon, zenith, climb) + horizon * zenith * climb * (1.0 - climb) * 1.1;
	// A low sun warms its whole side of the sky.
	col += sun_glow * pow(sd, 2.0) * (1.0 - climb) * smoothstep(0.45, 0.05, sun_dir.y) * 0.55;
	col += sun_glow * (pow(sd, 5.0) * 0.22 * (1.0 - up) + pow(sd, 40.0) * 0.45);
	col += moon_glow * (pow(md, 6.0) * 0.06 + pow(md, 80.0) * 0.12);
	if (d.y < 0.0) {
		col = mix(col, ground_tint * cloud_light, clamp(-d.y * 3.0, 0.0, 1.0));
	} else {
		if (stars > 0.0) {
			col += stars * star_field(d) * smoothstep(0.02, 0.25, d.y) * (1.0 - pow(md, 12.0));
		}
		vec2 uv = d.xz / (d.y + 0.22) * 0.3;
		float c = heap(uv);
		float a = smoothstep(cloud_cover, cloud_cover + 0.06, c) * smoothstep(0.03, 0.2, d.y);
		if (a > 0.0) {
			vec2 toward = normalize(light_dir.xz / (max(light_dir.y, 0.0) + 0.22) * 0.3 - uv + 1e-4);
			float lit = clamp(0.62 + (c - heap(uv + toward * 0.028)) * 5.0, 0.0, 1.0);
			float core = smoothstep(cloud_cover + 0.05, cloud_cover + 0.32, c);
			vec3 shade = mix(horizon, zenith, 0.35) * 0.78 + cloud_light * 0.12;
			vec3 bright = cloud_light + sun_glow * pow(sd, 3.0) * 0.5 + moon_glow * pow(md, 4.0) * 0.8;
			vec3 cloud = mix(bright, shade, clamp((1.0 - lit) * 0.8 + core * 0.35, 0.0, 1.0));
			col = mix(col, cloud, a * 0.94);
		}
	}
	// Mist takes the whole sky, thinnest overhead.
	if (d.y >= 0.0) {
		col = mix(col, sky_haze * (1.0 + 0.25 * pow(sd, 6.0)), (1.0 - pow(1.0 - fog_veil, 5.0)) * (1.0 - 0.12 * up));
	}
	COLOR = col + grain(d);
}
