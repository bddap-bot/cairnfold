// Every masonry piece past the near distance: a stone, tile or beam is a few pixels wide there, so its detail and moss
// average to the colour they scale (0.78 + 0.45 x its mean of 0.5) and its light varies too little across it to read
// per pixel. Only what costs nothing per fragment is kept: each value carried to the fragment, and each read of the room
// field, costs the Quest 2 for every far piece ("Far masonry", docs/design.md).
#include "res://src/sculpture.gdshaderinc"
#include "res://src/ground.gdshaderinc"
#include "res://src/bounce.gdshaderinc"
#include "res://src/piece.gdshaderinc"

// Palette.code's Element value for roof covering.
const float ELEMENT_ROOF = 2.0;
global uniform float window_night;
// WallLayout.GLASS.
uniform vec3 glass_colour;
varying vec3 given;
varying vec3 world_pos;
varying vec3 world_nrm;
#include "res://src/interior.gdshaderinc"

void vertex() {
	float element;
	float middle;
#ifdef BAKED
	// Masonry.bake: in the world's frame, never carried, and drawn only wholly past the near distance.
	{
		float occlusion = CUSTOM0.x;
		element = CUSTOM0.y;
		middle = CUSTOM0.z;
		world_pos = VERTEX;
		world_nrm = NORMAL;
#else
	mat4 piece = MODEL_MATRIX;
	if (piece_cut(piece, CAMERA_POSITION_WORLD) || piece_near_only(INSTANCE_CUSTOM.x)) {
		VERTEX = vec3(0.0);
	} else {
		float occlusion = piece_occlusion(INSTANCE_CUSTOM.x);
		element = INSTANCE_CUSTOM.y;
		middle = laid_point(piece[3].xyz).y;
		world_pos = laid_point((piece * vec4(VERTEX, 1.0)).xyz);
		world_nrm = laid_dir(normalize(mat3(piece) * NORMAL));
#endif
		ROOM_HERE;
		float ground = ground_settled(world_pos.xz);
		vec3 q = abs(element - ELEMENT_ROOF) < 0.5 ? read_over_cover(world_pos, world_nrm) : room_read(read_over(world_pos, world_nrm), world_nrm, middle);
		vec4 light = given_read(volume_coord(q, ground), lamp_over(world_pos, world_nrm, ground));
		given = light.rgb;
		// Glass (Stones.glazed): its colour is its night glow, which rides in the light so no value more reaches the fragment.
		if (COLOR.a < 0.5) {
			given += COLOR.rgb * window_night / max(glass_colour, vec3(0.004));
			COLOR.rgb = glass_colour;
		}
		// The sky's share rides where the glass mark was, and occlusion in the colour: two values more to the fragment cost
		// the Quest 2 1.6 to 2.1 ms over a large garden from the air.
		COLOR = vec4(COLOR.rgb * occlusion, light.a);
	}
}

void fragment() {
	// Each face shades flat: Meshes.plain_box shares its corners, whose averaged normals ran its light dark to light
	// across each face, a stripe along a far row of tiles.
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = dot(face, VIEW) < 0.0 ? -face : face;
	ALBEDO = SCULPTED ? SCULPTURE : COLOR.rgb;
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	EMISSION = ALBEDO * given;
	// Extrapolated past the triangle by MSAA, as in stone.gdshaderinc.
	TAKE_ROOM(clamp(COLOR.a, 0.0, 1.0));
}
