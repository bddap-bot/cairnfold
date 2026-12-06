// PIECE_CUSTOM: occlusion, material code, end turns. BAKED (Masonry.bake) carries the world frame's rows per vertex.
#ifdef BAKED
#define PIECE_MATRIX transpose(mat4(CUSTOM0, CUSTOM1, CUSTOM2, vec4(0.0, 0.0, 0.0, 1.0)))
#define PIECE_CUSTOM CUSTOM3
#else
#define PIECE_MATRIX MODEL_MATRIX
#define PIECE_CUSTOM INSTANCE_CUSTOM
#endif

#include "res://src/carried.gdshaderinc"

// piece_range: eye distances [x, y) an instance draws (Masonry._ranges); the rest collapse to a point. A baked far
// chunk is drawn only wholly past the near distance, so skips the test, which cost the Quest 2 0.3 ms over a hamlet.
#ifdef BAKED
bool piece_cut(mat4 piece, vec3 eye) {
	return false;
}
#else
instance uniform vec2 piece_range = vec2(0.0, 1e30);

bool piece_cut(mat4 piece, vec3 eye) {
	float d = distance(piece[3].xyz, eye);
	return d < piece_range.x || d >= piece_range.y;
}
#endif

// Masonry.NEAR_ONLY and FAR_ONLY ride on a piece's occlusion: a far row of tiles stands in for its tiles.
bool piece_near_only(float tag) {
	return tag >= 2.0 && tag < 4.0;
}

bool piece_far_only(float tag) {
	return tag >= 4.0;
}

float piece_occlusion(float tag) {
	return tag - (tag >= 4.0 ? 4.0 : tag >= 2.0 ? 2.0 : 0.0);
}
