shader_type spatial;
// 크라켄 촉수: 곧은 관(tentacle_tube)을 정점 셰이더에서 휘게 만듦 (마디 없이 매끈하게).
// 촉수는 로컬 +Y 로 뻗고, +Z 쪽으로 휨. 휘는 각도 θ(u) = pitch + curl·segs·(0.4u + 0.5u²) + 출렁임
// 빨판: 같은 재질을 쓰는 MultiMesh (UV2.x = 1 인 컵 모양 메쉬). 인스턴스마다 INSTANCE_CUSTOM =
//   (촉수 위 위치 u, 둘레 각도 — 0 = 배 쪽, 크기 — 그 자리 굵기에 대한 비율). 관과 똑같이 휘어서 늘 촉수에 붙어 있음.
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;   // 불투명 (반투명 겹침으로 깨져 보이던 문제)
#include "res://shaders/kraken_common.gdshaderinc"
uniform float arm_len = 8.0;
uniform int arm_steps = 28;         // 휘는 모양을 몇 번 나눠 계산할지 (Settings.arm_steps — 낮은 품질에서 줄임)
// 곡선 모드: 메쉬가 이미 원하는 곡선 모양 (크라켄의 배에 걸친 촉수). 관 정점은 UV = (둘레 0..1, 길이 u),
// 빨판은 MultiMesh 인스턴스 변환으로 자리 잡고 INSTANCE_CUSTOM = (u, 둘레 각도, 크기)
uniform bool spline_mode = false;
uniform float radius = 1.0;
uniform float tip = 0.12;          // 끝 굵기 비율
uniform float pitch = 0.0;
uniform float curl = 0.0;
uniform float segs = 10.0;
uniform float wave = 0.0;
uniform float wtime = 0.0;
uniform float sway = 0.0;           // 옆으로 살랑
uniform float hook = 0.0;           // hook_at 근처에서 확 꺾임 (판 테두리를 넘어 움켜쥘 때)
uniform float hook_at = 0.38;
uniform float tipback = 0.0;
uniform float wiggle = 0.0;        // 문어 다리처럼 흐물흐물 (길이를 따라 물결이 여러 번 지나감)
uniform float wig_t = 0.0;        // 끝부분을 다시 펴서 판 위에 착 눌러 붙임
varying float vs;                    // 뿌리부터 거리 (m)
varying vec2 vring;                  // 둘레 좌표 (각도는 조각에서 계산 — 이음새 없게)
varying float vrad;
varying vec3 lp;
varying float vsuck;                 // 1 = 빨판
varying float vcup;                  // 빨판 안쪽(0) ~ 테두리(1)
varying vec2 vsl;                    // 빨판 메쉬 위 자리 (주름 · 얼룩 무늬용, 빨판마다 다르게 보이도록 씨앗도 섞음)
varying float vseed;

float theta(float u) {
	return pitch + curl * segs * (0.4 * u + 0.5 * u * u) + wave * sin(wtime * 5.0 - u * segs * 0.7) * u
		+ hook * smoothstep(hook_at, hook_at + 0.22, u) - tipback * smoothstep(0.6, 1.0, u)
		+ wiggle * (sin(wig_t - u * 9.0) * (0.25 + u) + 0.45 * sin(wig_t * 1.63 - u * 17.0 + 1.3) * u * u);
}

// 문어 다리 굵기: 뿌리가 두툼하고 끝으로 급히 가늘어짐 + 근육이 꿈틀하며 부풀었다 줄었다
float rad_at(float u) {
	float base = radius * mix(1.0, tip, pow(u, 0.7));
	return base * (1.0 + wiggle * 0.16 * sin(wig_t * 1.3 - u * 13.0) * smoothstep(0.0, 0.3, u));
}

void vertex() {
	vsuck = step(0.5, UV2.x);
	vcup = UV.x;
	vsl = VERTEX.xz;
	vseed = fract(INSTANCE_CUSTOM.x * 37.1 + INSTANCE_CUSTOM.y * 5.3);
	if (spline_mode) {
		float su = vsuck > 0.5 ? INSTANCE_CUSTOM.x : UV.y;
		float sa = vsuck > 0.5 ? INSTANCE_CUSTOM.y : UV.x * 6.2831853;
		vec2 srr = vec2(sin(sa), cos(sa));
		float sr = rad_at(su);
		vs = su * arm_len;
		vring = srr;
		vrad = sr;
		lp = vec3(srr.x * sr, vs, srr.y * sr);
	} else {
	float u = vsuck > 0.5 ? INSTANCE_CUSTOM.x : clamp(VERTEX.y, 0.0, 1.0);    // 관 메쉬는 길이 1
	// 중심선: (z, y) 평면 위 곡선을 적분
	vec2 c = vec2(0.0);
	int N = clamp(arm_steps, 6, 28);   // 그래픽 품질에 따라 (높음 28)
	float ds = u * arm_len / float(N);
	for (int i = 0; i < N; i++) {
		float uu = (float(i) + 0.5) / float(N) * u;
		float th = theta(uu);
		c += vec2(sin(th), cos(th)) * ds;
	}
	float th = theta(u);
	vec3 T = vec3(0.0, cos(th), sin(th));
	vec3 Nn = vec3(0.0, -sin(th), cos(th));
	vec3 B = vec3(1.0, 0.0, 0.0);
	float r = rad_at(u);
	// 옆으로도 뱀처럼 꿈틀 (위아래 물결과 엇박자)
	float lat = sin(u * 3.0 + wtime * 0.7) * sway * u * arm_len * 0.1
		+ wiggle * arm_len * 0.035 * sin(wig_t * 0.83 - u * 7.0 + 0.6) * u;
	vec3 center = vec3(lat, c.y, c.x);
	vec2 rr;
	if (vsuck > 0.5) {
		// 빨판 컵: 로컬 y = 피부 바깥쪽, z = 촉수 길이 방향
		float a = INSTANCE_CUSTOM.y;
		rr = vec2(sin(a), cos(a));
		vec3 n = B * rr.x + Nn * rr.y;
		vec3 side = normalize(cross(T, n));
		float sz = r * INSTANCE_CUSTOM.z;
		VERTEX = center + n * r + (side * VERTEX.x + T * VERTEX.z + n * VERTEX.y) * sz;
		NORMAL = normalize(side * NORMAL.x + T * NORMAL.z + n * NORMAL.y);
	} else {
		rr = VERTEX.xz;              // 반지름 1 관의 둘레
		VERTEX = center + B * rr.x * r + Nn * rr.y * r;
		NORMAL = normalize(B * NORMAL.x + Nn * NORMAL.z + T * NORMAL.y);
	}
	vs = u * arm_len;
	vring = rr;
	vrad = r;
	lp = vec3(rr.x * r, vs, rr.y * r);
	}
}

void fragment() {
	vec3 q = lp * pattern_scale;
	float vang = atan(vring.x, vring.y);
	float belly = smoothstep(1.2, 0.3, abs(vang));
	float sk = 0.0;
	vec2 bump = vec2(0.0);
	float b1 = kn(q * 9.0) - 0.5;
	float wr = sin(vs * 6.0 / max(vrad, 0.1) + kn(q * 3.0) * 4.0);
	vec3 nb = vec3(bump.x * 0.8 + b1 * 0.3, wr * 0.12 + bump.y * 0.8, b1 * 0.3);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * (MODEL_MATRIX * vec4(nb * 0.4, 0.0))).xyz);
	vec3 alb;
	vec3 emi;
	float al;
	kraken_skin(q, dot(NORMAL, VIEW), belly, TIME, alb, emi, al);
	float rimlit = 0.4;
	float spec = 0.38;
	float s_rough = 0.0;
	if (vsuck > 0.5) {
		// 빨판: 살갗 색을 바탕으로 한 두툼한 근육 테 + 깊고 젖은 안쪽 컵 (방사형 주름 · 얼룩)
		float rim = smoothstep(0.5, 0.85, vcup);
		float ang = atan(vsl.y, vsl.x);
		vec3 sq = vec3(vsl.x * 4.0, vseed * 17.0, vsl.y * 4.0);
		float blot = kn(sq);                                   // 빨판마다 다른 얼룩
		float fine = kn(sq * 3.7 + 2.0);
		float ridge = 0.5 + 0.5 * sin(ang * 16.0 + blot * 5.0); // 컵 안쪽으로 모이는 주름
		ridge *= smoothstep(0.08, 0.35, vcup) * (1.0 - rim);
		// 테: 살갗보다 조금 밝고 탁한 살빛, 바깥으로 갈수록 살갗과 섞여 경계가 녹아듦
		// (배 쪽 살갗이 밝아 그대로 쓰면 연어색 도넛이 됨 → 몸통의 검붉은 살갗 색을 기준으로)
		vec3 lip = mix(skin_col * 0.75, vec3(0.3, 0.15, 0.13), 0.35);
		lip *= 0.6 + 0.6 * blot;                                       // 얼룩덜룩
		lip = mix(lip, lip * 0.45, smoothstep(0.62, 0.8, fine));        // 짙은 반점
		lip *= mix(0.55, 1.0, smoothstep(0.5, 0.62, vcup));            // 컵 들어가는 안쪽 가장자리는 어둡게 (경계선)
		lip = mix(lip, alb, smoothstep(0.9, 1.0, vcup) * 0.7);          // 바깥 가장자리는 살갗으로 녹아듦
		// 안쪽 컵: 거의 검붉은 그늘, 주름 등성이만 살짝 밝음
		vec3 cup = mix(vec3(0.05, 0.012, 0.012), vec3(0.2, 0.08, 0.07), smoothstep(0.1, 0.55, vcup));
		cup *= 0.7 + 0.55 * ridge + 0.2 * fine;
		alb = mix(cup, lip, rim);
		// 주름 · 오돌토돌한 테를 법선으로도 (빛이 닿으면 결이 보임)
		vec3 sb = vec3(cos(ang) * (ridge - 0.5) * 0.5 + (fine - 0.5) * 0.3, 0.0, sin(ang) * (ridge - 0.5) * 0.5 + (blot - 0.5) * 0.3);
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * (MODEL_MATRIX * vec4(sb * 0.35, 0.0))).xyz);
		emi = emi * mix(0.15, 0.5, rim) * (1.0 - min(aura, 1.0) * 0.8);   // 빨판은 오라로 물들지 않게
		al = mix(0.96, 0.9, rim);
		// 테는 근육처럼 덜 번들, 안쪽은 젖어서 번들
		s_rough = mix(-0.06, 0.38, rim) + 0.1 * fine;
	}
	ALBEDO = alb;
	EMISSION = emi;
	ROUGHNESS = 0.18 + 0.1 * kn(q * 14.0) + (0.25 - rimlit * 0.6) * vsuck + s_rough;   // 젖어 번들거리는 살갗
	SPECULAR = 0.55;
	RIM = rimlit;
	RIM_TINT = 0.7;
}
