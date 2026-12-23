shader_type spatial;
// 크라켄 몸 둘레 초록 오라 (공격 카드 테두리 빛과 같은 색).
// 몸을 법선 방향으로 부풀린 껍질의 '뒷면'만 그림 → 앞쪽은 몸통에 가려지고, 몸 윤곽 바깥으로 삐져나온 부분만 보여 후광이 됨.
// 몸 가까이는 진하고 바깥으로 갈수록 옅어짐. 물안개에 섞이면 하늘색이 돼서 안개는 끔. 천천히 숨 쉬듯 맥동
render_mode blend_add, unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 aura_col : source_color = vec3(0.45, 1.0, 0.32);
uniform float grow = 0.2;
uniform float strength = 0.9;
uniform float power = 1.5;
uniform float speed = 1.6;
// 눈 둘레는 오라를 지움: 눈이 오목한 눈두덩 속에 있어 부푼 껍질이 눈 앞을 지나가면 눈에 테가 생김
uniform vec3 eye_l = vec3(-1.57, 0.74, 1.3);
uniform vec3 eye_r = vec3(1.57, 0.74, 1.3);
uniform float eye_mask = 0.0;
// 껍질이 몸의 다른 부분(팔 · 머리) 바로 앞을 지나면 초록 줄이 그어져 보여서, 뒤 물체와 가까운 곳은 지움
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float soft = 14.0;
varying vec3 lp;

void vertex() {
	lp = VERTEX;
	VERTEX += NORMAL * grow;
}

void fragment() {
	float d = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float edge = pow(d, power);
	float pulse = 0.7 + 0.3 * sin(TIME * speed);
	// 일렁이는 결 (오라가 살아 있는 듯 위로 흘러감)
	float flick = 0.75 + 0.25 * sin(TIME * 2.4 - lp.y * 6.0 + sin(lp.x * 4.0 + TIME) * 1.5);
	float em = min(distance(lp, eye_l), distance(lp, eye_r));
	float mask = mix(1.0, smoothstep(0.5, 0.95, em), eye_mask);
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 up = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float gap = VERTEX.z - up.z / up.w;             // 껍질 뒤 물체까지 거리
	mask *= smoothstep(soft * 0.15, soft, gap);
	ALBEDO = aura_col * edge * strength * pulse * flick * mask;
	ALPHA = 1.0;
}
