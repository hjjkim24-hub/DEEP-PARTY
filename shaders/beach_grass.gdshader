shader_type spatial;
// 섬 풀: 땅 색(island_ground 의 풀 얼룩)과 같은 계산으로 색을 맞춰 땅에서 자연스럽게 솟아남. 바람에 살랑임. UV.y 0 뿌리 → 1 끝
render_mode cull_disabled, specular_disabled, skip_vertex_transform;
uniform vec3 grass_a : source_color = vec3(0.3, 0.45, 0.16);
uniform vec3 grass_b : source_color = vec3(0.46, 0.52, 0.22);
varying vec3 tint;
varying float vy;
varying vec3 up_v;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 x) {
	vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return 0.5 * noise(p) + 0.25 * noise(p * 2.1 + 3.7) + 0.125 * noise(p * 4.3 + 9.1) + 0.0625 * noise(p * 8.7 + 1.3); }

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vy = UV.y;
	vec3 g = mix(grass_a, grass_b, smoothstep(0.35, 0.7, fbm(o.xz * 0.18)));
	g = mix(g, vec3(0.6, 0.55, 0.32), smoothstep(0.62, 0.8, fbm(o.xz * 0.35 + 9.0)) * 0.55);
	tint = g * (0.82 + 0.36 * hash(o.xz));
	float gust = sin(TIME * 1.5 + o.x * 0.35 + o.z * 0.22) * 0.6 + sin(TIME * 3.7 + o.x * 1.3) * 0.25;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	w.x += gust * 0.07 * vy * vy;
	w.z += gust * 0.04 * vy * vy;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	up_v = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = up_v;
}

void fragment() {
	ALBEDO = tint * mix(0.72, 1.16, vy);
	NORMAL = normalize(up_v);        // 앞뒤 어느 쪽을 보든 땅과 같은 밝기로 (뒷면은 엔진이 뒤집어서 까맣게 됨)
	ROUGHNESS = 0.9;
}
