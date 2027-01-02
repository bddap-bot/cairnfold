shader_type spatial;
render_mode cull_disabled;

#include "res://src/sculpture.gdshaderinc"
#include "res://src/given.gdshaderinc"
#include "res://src/palette.gdshaderinc"

// scripts/turf.py, as plant.gdshaderinc wears it.
global uniform sampler2D leaves : filter_linear_mipmap, repeat_enable;
// Repeats of the leaves a metre.
const float LEAF_SCALE = 0.6;
varying vec2 on_mat;

uniform vec3 backlight : source_color = vec3(0.2, 0.3, 0.06);
// Past it leaves would be specks costing a full leaf each.
uniform float reach;
// Quality.FULL_LAYER.
uniform uint full_layer;

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float shown = 1.0;
	if ((CAMERA_VISIBLE_LAYERS & full_layer) == 0u) {
		shown = 1.0 - smoothstep(max(reach - 15.0, reach * 0.5), reach, distance(origin, CAMERA_POSITION_WORLD));
	}
	VERTEX *= shown;
	on_mat = (UV + 1.7 * origin.xz + 2.3 * origin.y) * length(MODEL_MATRIX[0].xyz) * LEAF_SCALE + fract(origin.zx * 7.3);
	// The ground height under its wall (IvyLayout.bake).
	float foot = COLOR.a;
	COLOR = vec4(seasoned(COLOR.rgb, season_foliage), 1.0);
	given = vec4(0.0);
	if (shown > 0.0) {
		// Read further out than a face reads (read_over), past the probes Bounce keeps dark for the room behind its wall,
		// so the sprig's light does not change as its wall falls on the grid.
		vec3 face = normalize(mat3(MODEL_MATRIX) * vec3(0.0, 0.0, 1.0));
		given = given_over(origin + face, face, foot);
	}
}

void fragment() {
	vec4 mat = texture(leaves, on_mat);
	// Whole leaves go from the card's middle outward, the lowest first, as a crown's do at its edge.
	if (mat.a < dot(UV, UV) * 1.1 - 0.1) {
		discard;
	}
	ALBEDO = SCULPTED ? SCULPTURE : mix(COLOR.rgb, SNOW, 0.7 * season_winter * smoothstep(0.65, 0.95, mat.a)) * (0.08 + 1.35 * mat.r);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX[1].xyz + VIEW_MATRIX[0].xyz) * (mat.r - 0.4) * 0.8);
	ROUGHNESS = 0.75;
	BACKLIGHT = SCULPTED ? vec3(0.0) : seasoned(backlight, season_foliage) * mat.r * (1.0 - season_winter);
	TAKE_GIVEN;
}
