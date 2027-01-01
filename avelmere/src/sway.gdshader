shader_type canvas_item;
// Plants lean gently in the wind. Roots stay put; tops move most.
void vertex() {
	vec2 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float h = max(0.0, -VERTEX.y);
	VERTEX.x += (sin(TIME * 1.3 + w.x * 0.013 + w.y * 0.021) + 0.5 * sin(TIME * 2.9 + w.x * 0.05)) * h * 0.016;
}
