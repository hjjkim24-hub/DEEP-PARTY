shader_type spatial;
// 바닷물 소용돌이 포탈: 가운데로 빨려 들어가는 나선 물결 + 흰 거품 줄기, 가운데는 깊고 어두운 구멍.
// 판(PlaneMesh)을 가운데로 깔때기처럼 끌어내림. open = 0(닫힘) ~ 1(활짝)
render_mode blend_mix, cull_disabled, depth_draw_opaque, specular_schlick_ggx;

uniform float open : hint_range(0.0, 1.0) = 1.0;
uniform float depth = 0.9;
uniform vec3 deep : source_color = vec3(0.01, 0.06, 0.09);
uniform vec3 water : source_color = vec3(0.06, 0.32, 0.38);
uniform vec3 foam : source_color = vec3(0.86, 0.93, 0.92);

varying float rr;

void vertex() {
	vec2 q = UV * 2.0 - 1.0;
	rr = length(q);
	float f = clamp(1.0 - rr, 0.0, 1.0);
	VERTEX.y -= f * f * depth * open;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x);
	// 가운데로 갈수록 빨리 도는 나선
	float sw = a * 3.0 + log(r + 0.04) * 5.0 + TIME * 5.0;
	float wave = 0.5 + 0.5 * sin(sw);
	float wave2 = 0.5 + 0.5 * sin(sw * 2.0 + 1.3 - TIME * 2.0);
	vec3 c = mix(deep, water, smoothstep(0.08, 0.75, r));
	c *= mix(0.75, 1.2, wave);
	float streak = smoothstep(0.78, 0.97, wave * 0.7 + wave2 * 0.3) * smoothstep(0.12, 0.45, r);
	float rim = smoothstep(0.68, 0.86, r) * (1.0 - smoothstep(0.9, 1.0, r));
	c = mix(c, foam, clamp(streak * 0.55 + rim * (0.25 + 0.35 * wave2), 0.0, 1.0));
	c *= mix(0.15, 1.0, smoothstep(0.0, 0.55, r));      // 가운데는 깊은 구멍처럼 어둡게
	ALBEDO = c;
	ROUGHNESS = mix(0.06, 0.5, streak + rim);
	SPECULAR = 0.7;
	// 열린 정도만큼 바깥에서부터 보임 (가장자리는 부드럽게)
	float edge = open * 1.0;
	ALPHA = (1.0 - smoothstep(edge - 0.12, edge, r)) * smoothstep(0.0, 0.05, open);
}
