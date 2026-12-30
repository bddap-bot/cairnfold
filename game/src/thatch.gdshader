shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// Its own faces see no room; without this a thatched village costs a Quest 2 5 ms more from the air at the ladder's top.
#define CEILING
#include "res://src/thatch.gdshaderinc"
