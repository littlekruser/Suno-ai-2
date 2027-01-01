shader_type canvas_item;
render_mode blend_mul, unshaded;
// Night: darkens everything to the sky's colour, then lets lamps and fires push the dark back.
uniform vec3 sky = vec3(1.0);
uniform int count = 0;
uniform vec4 lights[32];      // x, y, radius, flicker strength
uniform vec4 colors[32];
varying vec2 wp;
void vertex() { wp = VERTEX; }
void fragment() {
	vec3 c = sky; vec2 p = floor(wp / 2.0) * 2.0;
	for (int i = 0; i < count; i++) {
		vec2 d = (p - lights[i].xy) * vec2(1.0, 1.2);
		float r = lights[i].z * (1.0 + lights[i].w * 0.05 * sin(TIME * 9.0 + lights[i].x));
		float f = clamp(1.0 - length(d) / r, 0.0, 1.0);
		c += colors[i].rgb * f * f * 1.5;
	}
	COLOR = vec4(min(c, vec3(1.0)), 1.0);
}
