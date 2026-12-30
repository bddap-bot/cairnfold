// A code of the 10-bit scene buffer either way, for wide faint gradients, which band undithered. Cells fixed on the sky
// stay there as the head turns.
float grain(vec3 d) {
	uvec3 v = uvec3(ivec3(floor(d * 900.0)) + 2048);
	v = v * 1664525u + 1013904223u;
	v.x += v.y * v.z;
	v.y += v.z * v.x;
	v.z += v.x * v.y;
	v ^= v >> 16u;
	v.x += v.y * v.z;
	return (float(v.x >> 8u) / 16777216.0 - 0.5) * 0.002;
}
