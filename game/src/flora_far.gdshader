shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, diffuse_lambert_wrap, specular_disabled;

#include "res://src/sculpture.gdshaderinc"
#include "res://src/given.gdshaderinc"
#include "res://src/water.gdshaderinc"
#include "res://src/palette.gdshaderinc"
#include "res://src/flora_lod.gdshaderinc"

// INSTANCE_CUSTOM (written by Flora.Pool.add): r the bloom rank, shown while under season_bloom; zw the root's world xz.
uniform float stem;
// One triangle as large as the square it stands in for.
const float PATCH_SCALE = 1.41421356;
varying vec3 tint;

void vertex() {
	float ground = ground_at(INSTANCE_CUSTOM.zw);
	vec3 root = MODEL_MATRIX[3].xyz + vec3(0.0, ground, 0.0);
	float size = length(MODEL_MATRIX[1].xyz);
	float dist = distance(root, CAMERA_POSITION_WORLD);
	float fade = flora_fade(dist, draw_reach, draw_fade);
	float cover = 1.0 - max(bare(root.xz), bank(water_depth_at(root.xz)));
	// Land patches never float over ponds; water plants keep their own mesh.
	if (drowned(INSTANCE_CUSTOM.zw) || INSTANCE_CUSTOM.r >= season_bloom) {
		cover = 0.0;
	}
	float width = mix(0.11, 0.24, smoothstep(12.0, 50.0, dist));
	vec3 centre = root + vec3(0.0, stem * size * cover, 0.0);
	// A bloom faces the sky, so from the side it is a fleck lying on the grass, and only from above a whole one.
	vec2 petal = VERTEX.xy * vec2(1.0, mix(0.5, 1.0, abs(INV_VIEW_MATRIX[2].y)));
	vec3 world = centre + (INV_VIEW_MATRIX[0].xyz * petal.x + INV_VIEW_MATRIX[1].xyz * petal.y) * width * PATCH_SCALE * size * sqrt(fade) * cover;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	tint = COLOR.rgb;
	vec3 at = bounce_on_ground(root.xz);
	vec4 bounce = textureLod(bounce_volume, at, 0.0);
	given = vec4(given_back(at, bounce), bounce.a);
}

void fragment() {
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	ALBEDO = SCULPTED ? SCULPTURE : tint;
	ROUGHNESS = 0.9;
	TAKE_GIVEN;
}
