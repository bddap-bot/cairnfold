// For unshaded shaders: undoes Look's exposure, saturation and contrast so no hour, lamp or fog reaches a wheel icon. Saturation
// is applied after the tone curve and undone before it, where its inverse's square root matched day and night best.
global uniform vec3 view_grade;
// What the tone curve turns about.
const float MID_GREY = 0.18;

vec3 icon_look(vec3 c, vec3 normal) {
	c *= 0.75 + 0.25 * dot(normal, normalize(vec3(-0.3, 0.8, 0.5)));
	float grey = (c.r + c.g + c.b) / 3.0;
	c = max(mix(vec3(grey), c, inversesqrt(view_grade.y)), vec3(0.0));
	return MID_GREY * pow(c / MID_GREY, vec3(view_grade.z)) / view_grade.x;
}
