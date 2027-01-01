shader_type canvas_item;
// Paints the land. Reads which ground is on each tile, then roughens the borders so nothing looks like squares.
uniform sampler2D tiles : filter_nearest, repeat_disable;
uniform sampler2D atlas : filter_nearest, repeat_disable;
uniform sampler2D noise : filter_linear, repeat_enable;
varying vec2 wp;
const vec3 TINT = vec3(1.0);
int id_at(vec2 p) { ivec2 t = clamp(ivec2(floor(p / 32.0)), ivec2(0), ivec2(1023)); return int(texelFetch(tiles, t, 0).r * 255.0 + 0.5); }
vec3 pic(int id, vec2 p) {
	vec2 uv = mod(p, 64.0);
	return texelFetch(atlas, ivec2((id % 8) * 64, (id / 8) * 64) + ivec2(uv), 0).rgb;
}
bool built(int id) { return id >= 16 && id != 18; }        // straight edges: paving, planks, floors
bool water(int id) { return id <= 1; }
void vertex() { wp = VERTEX; }
void fragment() {
	vec2 p = floor(wp);
	int here = id_at(p);
	int id = here;
	vec3 n = texture(noise, p / 256.0).rgb;
	vec2 wob = (vec2(texture(noise, p / 256.0 + 0.37).r, n.r) - 0.5) * 24.0;
	if (!built(here)) {
		int j = id_at(p + wob);
		if (!built(j)) id = j;
	}
	vec3 big = texture(noise, p / 2600.0).rgb;
	vec3 c;
	if (id == 0 || id == 1 || id == 12) {
		float t = TIME * (id == 12 ? 2.0 : 5.0);
		vec2 q = p + floor(vec2(t + 3.0 * sin(p.y / 19.0 + TIME), 2.0 * sin(p.x / 23.0 + TIME * 0.8)));
		c = pic(id, q);
		c += (texture(noise, (p + vec2(t, -t * 0.6)) / 180.0).r - 0.5) * 0.10;
		if (id != 12) {                                        // foam where water meets land
			float d = 9.0;
			for (int k = 0; k < 8; k++) {
				float a = float(k) * 0.7854; vec2 o = vec2(cos(a), sin(a));
				for (float r = 3.0; r < 9.0; r += 3.0) { int j = id_at(p + wob + o * r); if (!water(j) && j != 17) d = min(d, r); }
			}
			float w = 4.5 + 2.5 * sin(TIME * 1.3 + n.g * 12.0);
			if (d <= 3.0 || (d <= w && n.r > 0.5)) c = mix(c, vec3(0.85, 0.95, 0.97), 0.62);
			if (id_at(p - vec2(0.0, 9.0)) == 17) c *= 0.62;      // shade under docks
		}
	} else if (id == 14) {
		c = pic(14, p + floor(vec2(sin(TIME * 0.3 + p.y / 40.0) * 3.0, TIME * 1.5)));
		c *= 0.9 + 0.25 * sin(TIME * 1.4 + n.g * 9.0);
	} else if (id == 7) {                                       // cliffs: top, bright rim, and a dark face to the south
		vec2 q = p + wob;
		if (id_at(q + vec2(0.0, 30.0)) != 7) {
			c = pic(22, p);
			if (id_at(q + vec2(0.0, 5.0)) != 7) c *= 0.7;
			if (id_at(q + vec2(0.0, 33.0)) == 7) c = vec3(0.77, 0.76, 0.72);
		} else {
			c = pic(7, p) * 1.05;
			if (id_at(q - vec2(0.0, 4.0)) != 7 || id_at(q - vec2(4.0, 0.0)) != 7) c *= 1.22;
			if (id_at(q + vec2(4.0, 0.0)) != 7) c *= 0.72;
			if (p.y < 235.0 * 32.0) c = mix(c, vec3(0.93, 0.96, 1.0), step(0.52, n.g) * 0.85);
		}
	} else {
		c = pic(id, p);
		if (id == 3) c = mix(c, c * vec3(1.16, 1.07, 0.72), smoothstep(0.45, 0.9, big.g));
		if (!built(id)) c *= 0.88 + 0.26 * big.r;
		if (id_at(p + wob - vec2(0.0, 12.0)) == 7 || id_at(p + wob - vec2(10.0, 4.0)) == 7) c *= 0.66;   // cliff shadow
		if (id != 15 && !built(id)) { for (int k = 0; k < 4; k++) { vec2 o = k == 0 ? vec2(3, 0) : k == 1 ? vec2(-3, 0) : k == 2 ? vec2(0, 3) : vec2(0, -3); if (id_at(p + wob + o) == 15) { c *= 0.86; break; } } }
	}
	COLOR = vec4(c * TINT, 1.0);
}
