shader_type canvas_item;
// 미니게임 소개 화면 배경: 깊은 바닷속. 먹색에 가까운 청록 → 아래로 갈수록 칠흑,
//   수면에서 비스듬히 내려오는 희미한 빛줄기, 천천히 가라앉는 바다눈(부유물), 강한 가장자리 어둠
uniform vec4 top_color : source_color = vec4(0.03, 0.09, 0.11, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.005, 0.015, 0.02, 1.0);
uniform vec4 spot_color : source_color = vec4(0.25, 0.45, 0.42, 1.0);
uniform vec4 stripe_color : source_color = vec4(0.8, 0.9, 0.85, 1.0);
uniform vec2 aspect = vec2(1.7778, 1.0);
uniform bool overlay = false;   // true: 그림 위에 겹칠 때 — 바다눈 · 빛줄기 · 가장자리 어둠만 (바탕은 투명)

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	vec3 c = mix(top_color.rgb, bottom_color.rgb, pow(uv.y, 0.8));
	vec2 p = uv * aspect;
	// 수면에서 비스듬히 내려오는 빛줄기 (천천히 일렁임)
	float rays = 0.0;
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float x = 0.2 + fi * 0.36 + sin(TIME * 0.15 + fi * 1.7) * 0.06;
		float d = abs(p.x - x - p.y * 0.35);
		float w = 0.05 + 0.04 * sin(fi * 2.3);
		rays += smoothstep(w, 0.0, d) * (0.5 + 0.5 * sin(TIME * 0.3 + fi * 3.1)) * (1.0 - uv.y) * (1.0 - uv.y);
	}
	c += spot_color.rgb * rays * 0.18;
	// 위쪽 수면 일렁임 (아주 옅게)
	float caus = noise(p * 6.0 + vec2(TIME * 0.1, TIME * 0.05)) * noise(p * 9.0 - vec2(TIME * 0.08, 0.0));
	c += spot_color.rgb * caus * (1.0 - uv.y) * 0.08;
	// 바다눈: 천천히 가라앉는 작은 부유물
	for (int l = 0; l < 2; l++) {
		float sc = l == 0 ? 55.0 : 30.0;
		vec2 q = p * sc + vec2(sin(TIME * 0.2 + float(l)) * 0.8, -TIME * (l == 0 ? 0.6 : 1.1));
		vec2 g = floor(q);
		float h = hash(g + float(l) * 17.0);
		vec2 f = fract(q) - vec2(hash(g + 3.1), hash(g + 7.7));
		float dot_ = smoothstep(0.08 + float(l) * 0.04, 0.0, length(f)) * step(0.93, h);
		c += stripe_color.rgb * dot_ * (l == 0 ? 0.06 : 0.1) * (1.0 - uv.y * 0.5);
	}
	// 가장자리 어둡게 (진하게)
	vec2 q2 = uv - 0.5;
	c *= 1.0 - dot(q2, q2) * 1.6;
	if (overlay) {
		// 바탕색 없이 더해지는 빛(바다눈 · 빛줄기)과 가장자리 어둠만
		vec3 base = mix(top_color.rgb, bottom_color.rgb, pow(uv.y, 0.8));
		vec3 add = max(c / max(1.0 - dot(q2, q2) * 1.6, 0.05) - base, vec3(0.0));
		float vig = clamp(dot(q2, q2) * 1.5, 0.0, 0.85);
		COLOR = vec4(add * 0.8, 0.0) + vec4(0.0, 0.0, 0.0, vig);
		COLOR.rgb = mix(add * 0.8, vec3(0.0), vig);
		COLOR.a = max(vig, length(add) * 0.8);
	} else {
		COLOR = vec4(max(c, vec3(0.0)), 1.0);
	}
}
