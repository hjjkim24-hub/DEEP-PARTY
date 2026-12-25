shader_type spatial;
// 바다 밑 모래 바닥: 모래 결, 불규칙한 둔덕, 비탈은 바위, 깊은 곳은 어둡게, 일렁이는 물빛
#include "res://shaders/noise.gdshaderinc"

uniform vec3 sand_a : source_color = vec3(0.6, 0.58, 0.47);
uniform vec3 sand_b : source_color = vec3(0.43, 0.49, 0.4);
uniform vec3 rock_c : source_color = vec3(0.38, 0.4, 0.38);
uniform float caustic_strength = 0.34;
// 고해상도 모래 디테일 (반복 텍스처, 두 가지 크기로 섞어서 반복이 티 안 나게)
uniform sampler2D sand_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float detail_scale = 2.4;
// 길 자국(R) · 칸 둘레 그늘(G)
uniform sampler2D path_mask : filter_linear, repeat_disable;
uniform vec4 board_rect = vec4(-18.0, -16.0, 36.0, 32.0);
uniform float road = 0.0;       // 1 = 칸을 잇는 길을 어두운 자갈 돌길로 또렷하게 (깔끔한 판)
varying vec3 wpos;
varying vec3 wnorm;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	return lut2(p);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * noise(p); p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 3.7; a *= 0.5; }
	return v;
}
// 자갈 무늬: 가장 가까운 점까지 거리 + 그 점의 번호
vec3 cells(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 id = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(hash(i + g), hash(i + g + 17.3)) * 0.8 + 0.1;
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; id = i + g; }
			else if (d < d2) { d2 = d; }
		}
	}
	return vec3(d2 - d1, hash(id), d1);
}
float caustic(vec2 p, float t) {
	float a = sin(p.x * 3.1 + sin(p.y * 2.3 + t) * 1.7 + t);
	float b = sin(p.y * 3.7 + sin(p.x * 1.9 - t * 1.3) * 1.5 - t * 0.8);
	return pow(max(a * b, 0.0), 2.5);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// 모래 표면 높낮이: 줄무늬 없이 불규칙하게 쌓인 얕은 둔덕 + 발자국 같은 옴폭한 자국 + 모래알
float sand_h(vec2 p) {
	vec2 w = p + vec2(noise(p * 0.35 + 3.0), noise(p * 0.35 - 5.0)) * 2.2;
	float mound = fbm(w * 0.55);
	float dimple = smoothstep(0.62, 0.8, noise(p * 1.7 + 21.0));
	return mound * 0.16 - dimple * 0.035 + noise(p * 7.0) * 0.014 + noise(p * 2.6) * 0.03;
}

void fragment() {
	vec2 p = wpos.xz;
	float n = fbm(p * 0.12);
	vec3 c = mix(sand_a, sand_b, smoothstep(0.3, 0.7, n));
	// 밝은 모래 자리, 초록 이끼 얼룩
	c = mix(c, vec3(0.8, 0.76, 0.62), smoothstep(0.55, 0.75, fbm(p * 0.07 + 4.0)) * 0.6);
	c = mix(c, vec3(0.32, 0.46, 0.3), smoothstep(0.62, 0.8, fbm(p * 0.1 - 7.0)) * 0.55);
	// 고운 모래 · 굵은 모래가 섞인 얼룩, 바닥에 깔린 어두운 침전물
	float coarse = smoothstep(0.45, 0.7, fbm(p * 0.9 + 13.0));
	c *= mix(1.0, 0.9, coarse);
	c = mix(c, c * vec3(0.8, 0.82, 0.8), smoothstep(0.6, 0.85, fbm(p * 0.33 + 31.0)) * 0.5);
	c *= 0.93 + 0.14 * noise(p * 6.0);
	// 다져진 길 + 군데군데 박힌 자갈
	vec2 m = texture(path_mask, (p - board_rect.xy) / board_rect.zw).rg;
	float edge = (fbm(p * 1.4 + 9.0) - 0.5) * mix(0.45, 0.18, road);
	float path = smoothstep(0.3, 0.62, m.r + edge);
	vec3 cel = cells(p * 2.6);
	float stones = smoothstep(0.04, 0.12, cel.x) * step(0.35, cel.y) * smoothstep(0.55, 0.85, m.r + edge * 0.5);
	vec3 trod = mix(vec3(0.5, 0.47, 0.38), vec3(0.44, 0.43, 0.36), noise(p * 3.0));
	vec3 stone_c = mix(vec3(0.5, 0.49, 0.43), vec3(0.58, 0.54, 0.46), cel.y) * (0.85 + 0.15 * noise(p * 9.0));
	// 깔끔한 판: 모래보다 확실히 어두운 자갈 돌길 + 가장자리 연한 띠 (길이 한 줄로 이어져 보이게)
	trod = mix(trod, mix(vec3(0.22, 0.215, 0.19), vec3(0.28, 0.265, 0.23), noise(p * 2.0)), road);
	stone_c = mix(stone_c, stone_c * 0.78, road);
	float rim = smoothstep(0.15, 0.4, m.r + edge) * (1.0 - smoothstep(0.42, 0.62, m.r + edge));
	c = mix(c, trod, path * mix(0.8, 0.95, road));
	c = mix(c, stone_c, stones * 0.7);
	c = mix(c, vec3(0.7, 0.66, 0.55), rim * 0.55 * road);
	c *= 1.0 - 0.1 * path * (1.0 - stones) * smoothstep(0.08, 0.0, cel.x);
	// 칸 둘레 접지 그늘
	c *= 1.0 - 0.38 * m.g;
	// 비탈은 결이 있는 바위
	float slope = 1.0 - wnorm.y;
	float strata = 0.9 + 0.1 * sin(wpos.y * 3.2 + fbm(p * 0.6) * 3.0);
	vec3 rock = rock_c * (0.7 + 0.45 * fbm(p * 0.9 + wpos.y * 0.3)) * strata;
	rock = mix(rock, vec3(0.3, 0.42, 0.32), smoothstep(0.55, 0.8, fbm(p * 0.5 + wpos.y * 0.4)) * 0.5);
	c = mix(c, rock, smoothstep(0.2, 0.45, slope));
	c *= 1.0 - 0.55 * smoothstep(-0.5, -5.0, wpos.y);
	// 고해상도 모래 결 (색 · 노멀). 가까이서 또렷, 멀리선 밉맵으로 자연스럽게
	vec2 uv1 = p / detail_scale;
	vec2 uv2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / (detail_scale * 2.7) + 0.37;
	vec3 d1 = texture(sand_albedo, uv1).rgb;
	vec3 d2 = texture(sand_albedo, uv2).rgb;
	float mixk = smoothstep(0.35, 0.65, noise(p * 0.15));
	vec3 det = mix(d1, d2, mixk) / vec3(0.66, 0.63, 0.53);
	float rocky = smoothstep(0.2, 0.45, 1.0 - wnorm.y);
	c *= mix(vec3(1.0), det, 0.85 * (1.0 - rocky) * (1.0 - stones * 0.6));
	vec3 n1 = texture(sand_normal, uv1).rgb * 2.0 - 1.0;
	vec3 n2 = texture(sand_normal, uv2).rgb * 2.0 - 1.0;
	vec2 tn = mix(n1.xy, n2.xy, mixk) * (1.0 - rocky);
	// 굴곡 노멀 (평평한 모래 · 길 위에서만, 길은 약하게)
	float flatness = smoothstep(0.75, 0.95, wnorm.y);
	float e = 0.06;
	float h0 = sand_h(p);
	float hx = sand_h(p + vec2(e, 0.0));
	float hz = sand_h(p + vec2(0.0, e));
	vec2 g = vec2(hx - h0, hz - h0) / e * flatness * (1.0 - 0.6 * path);
	vec3 wn = normalize(wnorm + vec3(-g.x, 0.0, -g.y) * 1.1 + vec3(tn.x, 0.0, -tn.y) * 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	// 낮은 곳은 살짝 어둡고 젖은 느낌
	float low = smoothstep(0.1, 0.03, h0);
	c *= 1.0 - 0.1 * low;
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.8, low);
	AO = 1.0 - 0.35 * m.g;
	AO_LIGHT_AFFECT = 0.4;
	// 모래알 반짝
	vec2 cell = floor(p * 14.0);
	vec2 gp = fract(p * 14.0) - 0.5 + (vec2(hash(cell + 1.7), hash(cell + 5.3)) - 0.5) * 0.5;
	// 둥글고 작은 점으로 (예전엔 칸 전체가 칠해져서 바닥에 흰 네모 종이가 흩어진 것처럼 보였음)
	float glint = step(0.993, hash(cell)) * smoothstep(0.17, 0.0, length(gp)) * (0.5 + 0.5 * sin(TIME * 3.0 + hash(cell + 3.1) * 40.0)) * 2.2;
	float t = TIME * 0.5;
	float cs = caustic(p * 0.35, t) + 0.6 * caustic(p * 0.6 + 3.1, t * 1.3);
	EMISSION = vec3(0.8, 0.95, 0.9) * glint * 0.35 + vec3(0.35, 0.62, 0.52) * cs * caustic_strength * clamp(wnorm.y, 0.0, 1.0) * (1.0 - smoothstep(-1.0, -4.0, wpos.y));
}
