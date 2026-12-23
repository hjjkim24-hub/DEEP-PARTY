shader_type spatial;
// 물 위 섬 땅: 물에 잠긴 모래(물이끼) → 물가 젖은 모래(번들) → 마른 모래(바람 물결) → 풀밭(얼룩덜룩, 마른 풀 섞임).
// 칸 · 길 자리(path_mask)는 사람이 밟아 다져진 흙길 (모래밭에선 짙게 다져진 모래).
// 풀밭이 될 자리는 꼭짓점 색 COLOR.r (스크립트가 해안에서 떨어진 정도로 계산), 젖음은 높이(water_y) 기준.
render_mode cull_back, specular_schlick_ggx;

uniform sampler2D sand_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_mask : filter_linear, repeat_disable;
uniform vec4 board_rect = vec4(-25.0, -21.0, 50.0, 42.0);
uniform float water_y = -0.45;
uniform vec3 dry_sand : source_color = vec3(0.72, 0.62, 0.46);
uniform vec3 wet_sand : source_color = vec3(0.44, 0.36, 0.26);
uniform vec3 grass_a : source_color = vec3(0.3, 0.45, 0.16);
uniform vec3 grass_b : source_color = vec3(0.46, 0.52, 0.22);
uniform vec3 dirt : source_color = vec3(0.47, 0.37, 0.26);

varying vec3 wp;
varying float grassy;
varying vec3 wn;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 x) {
	vec2 i = floor(x);
	vec2 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	return 0.5 * noise(p) + 0.25 * noise(p * 2.1 + 3.7) + 0.125 * noise(p * 4.3 + 9.1) + 0.0625 * noise(p * 8.7 + 1.3);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	grassy = COLOR.r;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv = wp.xz * 0.22;
	vec3 a = texture(sand_albedo, uv).rgb;
	vec3 a2 = texture(sand_albedo, uv * 0.31 + 0.37).rgb;
	float lum = dot(mix(a, a2, 0.45), vec3(0.333));
	// 모래: 바람 물결무늬 · 조개 부스러기
	float rip = sin(wp.x * 4.6 + wp.z * 1.7 + fbm(wp.xz * 0.6) * 6.0) * 0.5 + 0.5;
	vec3 sand = dry_sand * mix(0.84, 1.1, lum) * mix(0.95, 1.03, rip);
	float speck = step(0.986, hash(floor(wp.xz * 30.0)));
	sand = mix(sand, vec3(0.97, 0.95, 0.9), speck * 0.5);
	// 풀: 큰 얼룩(짙고 옅은 풀) + 잔 얼룩 + 마른 풀 + 풀 사이로 비치는 흙
	float n1 = fbm(wp.xz * 0.18);
	float n2 = fbm(wp.xz * 1.3 + 5.0);
	vec3 grass = mix(grass_a, grass_b, smoothstep(0.35, 0.7, n1));
	grass *= mix(0.78, 1.12, n2);
	grass = mix(grass, vec3(0.6, 0.55, 0.32), smoothstep(0.62, 0.8, fbm(wp.xz * 0.35 + 9.0)) * 0.55);   // 마른 풀
	float blade = noise(wp.xz * 38.0);
	grass *= mix(0.86, 1.08, blade);
	// 풀밭 가장자리는 들쭉날쭉 (모래 위로 풀이 조금씩 번짐)
	float g = smoothstep(0.35, 0.65, grassy + (fbm(wp.xz * 0.7) - 0.5) * 0.55);
	vec3 c = mix(sand, grass, g);
	// 길: 다져진 흙 (풀밭) / 다져진 모래 (해변) — 가장자리는 풀이 듬성듬성
	vec2 muv = (wp.xz - board_rect.xy) / board_rect.zw;
	vec2 pm = texture(path_mask, muv).rg;
	float path = max(pm.r, pm.g * 0.85);
	path = smoothstep(0.15, 0.75, path + (fbm(wp.xz * 1.6) - 0.5) * 0.35);
	vec3 path_c = mix(sand * vec3(0.86, 0.82, 0.76), dirt * mix(0.8, 1.15, fbm(wp.xz * 2.2)), g);
	c = mix(c, path_c, path * 0.92);
	// 가파른 비탈 (계단식 단 가장자리 · 협곡 벽): 층층이 쌓인 바위 절벽 (위쪽 가장자리엔 풀이 늘어짐)
	float steep = 1.0 - smoothstep(0.5, 0.75, wn.y);
	// 벽면 좌표: 벽이 바라보는 쪽에 맞춰 (x,y) / (z,y) 두 방향을 섞음 → 세로로 늘어진 줄무늬가 안 생김
	float bx = smoothstep(0.3, 0.7, abs(wn.x) / (abs(wn.x) + abs(wn.z) + 0.001));
	vec2 r1 = vec2(wp.x, wp.y);
	vec2 r2 = vec2(wp.z, wp.y);
	float layer_n = mix(fbm(r1 * vec2(0.35, 0.0) + 2.0), fbm(r2 * vec2(0.35, 0.0) + 2.0), bx);
	// 층: 두께가 들쭉날쭉한 바위 켜 (켜 사이 어두운 틈)
	float ly = wp.y * 1.6 + layer_n * 1.4;
	float seam = smoothstep(0.4, 0.5, abs(fract(ly) - 0.5));      // 켜 경계에서만 1
	float band = hash(vec2(floor(ly), 3.1));
	float bl = mix(fbm(r1 * vec2(1.1, 2.4)), fbm(r2 * vec2(1.1, 2.4)), bx);
	float fine = mix(noise(r1 * 9.0), noise(r2 * 9.0), bx);
	vec3 rock = mix(vec3(0.36, 0.32, 0.28), vec3(0.6, 0.54, 0.45), band * 0.6 + bl * 0.4) * mix(0.85, 1.08, fine);
	rock *= 1.0 - seam * 0.3 * smoothstep(0.35, 0.65, bl);      // 켜 틈은 군데군데만 (자로 그은 줄처럼 안 보이게)
	// 진짜 바위 결: 두 크기로 겹쳐 반복 무늬를 숨김
	vec3 t1 = mix(texture(rock_albedo, r1 * 0.17).rgb, texture(rock_albedo, r2 * 0.17).rgb, bx);
	vec3 t2 = mix(texture(rock_albedo, r1.yx * 0.43 + 0.31).rgb, texture(rock_albedo, r2.yx * 0.43 + 0.31).rgb, bx);
	vec3 tr = mix(t1, t2, 0.4);
	float tl = dot(tr, vec3(0.333));
	rock = mix(rock, vec3(tl) * vec3(1.12, 1.0, 0.86) * 1.5, 0.35) * mix(0.55, 1.55, smoothstep(0.08, 0.5, tl));
	// 세로 금 (바위가 쪼개진 틈)
	float vc = mix(noise(vec2(wp.x * 1.3, floor(ly) * 7.0)), noise(vec2(wp.z * 1.3, floor(ly) * 7.0)), bx);
	rock *= 1.0 - smoothstep(0.9, 0.97, vc) * 0.4;
	// 이끼 · 물 자국: 켜 윗면과 아래쪽에 초록 얼룩
	float moss = smoothstep(0.55, 0.8, mix(fbm(r1 * 0.8 + 7.0), fbm(r2 * 0.8 + 7.0), bx));
	rock = mix(rock, vec3(0.26, 0.34, 0.17), moss * 0.55);
	c = mix(c, rock, steep * (1.0 - path * 0.8 * smoothstep(0.35, 0.6, wn.y)));
	// 젖음 · 물에 잠긴 곳
	float above = wp.y - water_y;
	float wet = 1.0 - smoothstep(0.02, 0.32 + 0.08 * noise(wp.xz * 0.9), above);
	c = mix(c, wet_sand * mix(0.85, 1.1, lum), wet * (1.0 - g));
	float under = smoothstep(0.0, -0.6, above);
	c = mix(c, c * vec3(0.55, 0.78, 0.7), under);
	ALBEDO = c;
	if (steep > 0.01) {
		// 벽면 요철: 두 방향 바위 결을 벽이 보는 쪽에 맞춰 섞어 진짜 울퉁불퉁하게
		vec3 n1w = texture(rock_normal, r1 * 0.17).rgb * 2.0 - 1.0;
		vec3 n2w = texture(rock_normal, r2 * 0.17).rgb * 2.0 - 1.0;
		vec3 bump = mix(vec3(n1w.x, n1w.y, 0.0), vec3(0.0, n2w.y, n2w.x), bx);
		vec3 wn2 = normalize(wn + bump * 1.1 * steep);
		NORMAL = normalize((VIEW_MATRIX * vec4(wn2, 0.0)).xyz);
	}
	NORMAL_MAP = texture(sand_normal, uv).rgb;
	NORMAL_MAP_DEPTH = mix(mix(0.9, 0.3, wet), 0.5, g) * (1.0 - steep);   // 벽면엔 바닥 무늬 결을 안 씀 (늘어져 보임)
	ROUGHNESS = mix(mix(mix(0.95, 0.25, wet), 0.9, g), 0.85, steep);
	SPECULAR = mix(0.3, 0.6, wet);
}
