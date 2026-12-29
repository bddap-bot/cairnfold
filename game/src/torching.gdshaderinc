#include "res://src/sculpture.gdshaderinc"
#include "res://src/ground.gdshaderinc"
#include "res://src/bounce.gdshaderinc"
#include "res://src/carried.gdshaderinc"
#include "res://src/detail.gdshaderinc"

// Raw like the stones' instance colours, as plaster's is.
uniform vec3 albedo;
// Its build's plaster swatch over the first (Palette.tint).
instance uniform vec3 tint = vec3(1.0);
instance uniform vec3 backing_tint = vec3(1.0);

varying vec3 world_pos;
varying vec3 world_nrm;
#include "res://src/interior.gdshaderinc"
varying vec3 bounce_at;
varying vec3 lamp_at;

// Interior.CLEAR_IN and CLEAR_OUT.
const float ROOM_IN = 1.0;
const float ROOM_OUT = 2.5;
// Torching this far past the centre line still lies over the wall below, inside its outer face.
const float ROOM_TORCHING_REACH = 0.3;
// Metres past the centre line the field's slope holds to, its outermost texels (Interior.SHELL_FIELD) blending into none;
// a read this far out is clear of the room as it is.
const float SLOPE_REACH = 0.9;

// Stepped along the field, as the lime itself faces down and in: into the room over all of its wall, where room_moves
// parts a wall's two faces down its middle and would light the lining's edge from outside, and out of it under the eaves. Over an
// opening it stays, lit through it.
vec2 clear_of_wall(vec2 xz) {
#ifdef ROOMLESS
	return xz;
#else
	vec4 room = room_at(xz);
	float inside = room.x;
	bool across_opening = inside <= 0.0 && inside > -ROOM_TORCHING_REACH && fract(room.a) > 0.1;
	float to = inside > -ROOM_TORCHING_REACH ? max(inside, ROOM_IN) : inside > -SLOPE_REACH ? -ROOM_OUT : inside;
	float texel = bounce_grid.y / float(textureSize(room_field, 0).x);
	vec2 slope = vec2(
		room_at(xz + vec2(texel, 0.0)).x - room_at(xz - vec2(texel, 0.0)).x,
		room_at(xz + vec2(0.0, texel)).x - room_at(xz - vec2(0.0, texel)).x) / (2.0 * texel);
	float steep = dot(slope, slope);
	return across_opening || steep < 0.25 ? xz : xz + slope * (to - inside) / steep;
#endif
}

void vertex() {
	world_pos = laid_point((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
	world_nrm = laid_dir(normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz));
	float ground = ground_settled(world_pos.xz);
	ROOM_HERE;
	// The probes beside it stand among the tiles; the floor's see the room through its doors. A gable's outer backing
	// (COLOR.r) shows where its courses stop short of the apex, so it reads the air outside as their stones do.
	bool outside = COLOR.r > 0.5 && !within_walls(world_pos.xz + world_nrm.xz * 0.5);
	bounce_at = outside ? bounce_over(world_pos, world_nrm, ground) : bounce_on_ground(clear_of_wall(world_pos.xz));
	lamp_at = lamp_over(world_pos, world_nrm, ground);
}

void fragment() {
	vec3 p = world_pos * 1.7;
	vec3 n = abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float grain = COLOR.r > 0.5 ? (n.x > n.z ? texture(detail, p.yz).r : texture(detail, p.xy).r) : texture(detail, p.xz).r;
	ALBEDO = SCULPTED ? SCULPTURE : albedo * mix(tint, backing_tint, COLOR.r) * (0.78 + grain * 0.45);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	vec4 bounce = texture(bounce_volume, bounce_at);
	EMISSION = ALBEDO * given_back(lamp_at, bounce);
	TAKE_ROOM(bounce.a);
}
