// 크라켄 공통 피부: 실제 심해 문어처럼 짙은 적갈색 살갗 + 색소포 얼룩 · 그물 무늬 + 연한 배 쪽.
// 형광은 없음 — 공격 직전(glow)에만 몸 속에서 독빛이 번짐. (kraken_body / kraken_arm 이 같이 씀)
uniform vec3 skin_col : source_color = vec3(0.42, 0.1, 0.09);    // 검붉은 심해 살갗 (2026-12-08 더 무섭게)
uniform vec3 mottle_col : source_color = vec3(0.07, 0.015, 0.02);
uniform vec3 belly_col : source_color = vec3(0.5, 0.34, 0.3);
uniform vec3 neon : source_color = vec3(0.3, 0.75, 0.18);    // 공격 직전 달아오르는 독빛
uniform vec3 deep : source_color = vec3(0.02, 0.2, 0.08);   // (예전 값 — 안 씀)
uniform vec3 vein_col : source_color = vec3(0.75, 1.0, 0.2); // (예전 값 — 안 씀)
uniform float bio = 1.0;          // 살 속 비침 세기 (미니게임은 낮게)
uniform float glow = 0.0;          // 공격 직전 확 달아오름
uniform float aura = 0.0;          // 몸 가장자리 초록 오라 (보드 크라켄)
uniform float pattern_scale = 1.0;
uniform float opacity = 0.82;
// 실제 문어 살갗 그림 (런웨이, textures/kraken/skin.png) — 세 방향으로 비춰 입힘. 0 이면 안 씀 (미니게임 크라켄 등)
uniform sampler2D skin_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float skin_tex_amt = 0.0;
uniform float skin_tex_scale = 0.35;
uniform float rim_red = 0.0;      // 어두운 물속에서도 윤곽이 보이게 가장자리에 붉은 역광 (보드 크라켄)

// sin() 해시는 좌표가 커지면 정밀도가 깨져 네모난 얼룩(깨진 픽셀)이 생김 → sin 없는 해시로
float kh(vec3 p) {
	p = mod(p, 1024.0);
	vec3 p3 = fract(p * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}
float kn(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(kh(i), kh(i + vec3(1, 0, 0)), f.x), mix(kh(i + vec3(0, 1, 0)), kh(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(kh(i + vec3(0, 0, 1)), kh(i + vec3(1, 0, 1)), f.x), mix(kh(i + vec3(0, 1, 1)), kh(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float kfbm(vec3 p) {
	return kn(p) * 0.5 + kn(p * 2.03) * 0.25 + kn(p * 4.1) * 0.125 + kn(p * 8.3) * 0.0625;
}
// 가지 뻗은 핏줄 (능선 노이즈)
float veins(vec3 p) {
	float v = 1.0 - abs(kfbm(p) * 2.0 - 1.0);
	float w = 1.0 - abs(kfbm(p * 2.3 + 11.0) * 2.0 - 1.0);
	return pow(v, 9.0) + pow(w, 12.0) * 0.6;
}

// 피부 계산: 색(albedo), 빛(emission), 투명도(alpha). q = 무늬 좌표, nv = 시선과 노멀의 내적
void kraken_skin(vec3 q, float nv, float belly, float t, out vec3 alb, out vec3 emi, out float alpha) {
	float fres = pow(1.0 - clamp(nv, 0.0, 1.0), 2.5);
	float n1 = kfbm(q * 1.1);
	// 색소포: 큰 얼룩 + 얼룩 사이 그물 무늬 + 잔 점
	float patch = smoothstep(0.44, 0.64, kfbm(q * 1.7 + 3.0));
	float net = veins(q * 2.4);
	float speck = smoothstep(0.76, 0.9, kn(q * 13.0 + 7.0));
	// 등 쪽 하얀 돌기 반점 (문어 특유의 흰 점)
	float pale = smoothstep(0.82, 0.94, kn(q * 4.2 + 17.0)) * (1.0 - belly);
	vec3 c = mix(skin_col * 0.85, skin_col * vec3(1.25, 1.05, 0.95) + vec3(0.04, 0.015, 0.0), n1);
	c = mix(c, mottle_col, patch * 0.65);
	c = mix(c, mottle_col * 0.8, clamp(net, 0.0, 1.0) * 0.35);
	c = mix(c, mottle_col * 0.6, speck * 0.45);
	if (skin_tex_amt > 0.0) {
		// 무늬 좌표 공간의 면 방향(미분으로 구함)에 따라 세 평면 그림을 섞음 → 이음새 없이 몸 전체에
		vec3 fn = normalize(cross(dFdx(q), dFdy(q)) + vec3(1e-5));
		vec3 bw = pow(abs(fn), vec3(4.0));
		bw /= (bw.x + bw.y + bw.z);
		vec3 sq = q * skin_tex_scale;
		vec3 tx = texture(skin_tex, sq.yz).rgb * bw.x + texture(skin_tex, sq.zx).rgb * bw.y + texture(skin_tex, sq.xy).rgb * bw.z;
		c = mix(c, tx * vec3(0.85, 0.76, 0.72), skin_tex_amt);
	}
	c = mix(c, belly_col * 0.8, pale * 0.5);
	c = mix(c, belly_col, belly * 0.85);
	// 얇은 가장자리는 살이 비쳐 붉게
	c += vec3(0.22, 0.04, 0.03) * fres * 0.6;
	alb = c;
	emi = (vec3(0.4, 0.06, 0.04) * fres * 0.35 + c * 0.05) * bio
		+ neon * glow * (0.5 + fres) * (0.4 + net)
		+ neon * pow(fres, 3.0) * aura * 0.6 * (0.7 + 0.3 * sin(t * 1.6))
		+ vec3(0.75, 0.12, 0.07) * pow(fres, 2.2) * rim_red;
	alpha = 1.0;
}
