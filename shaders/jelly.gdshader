shader_type spatial;
// 실사풍 해파리: 거의 투명한 갓 (가장자리만 빛을 받아 밝음 · 방사형 관 무늬) + 길게 늘어져 헤엄치듯 흔들리는 촉수 · 입팔
// part 0 = 갓 (board_world 의 _jelly_bell 메쉬: 바닥이 뚫린 종 모양, UV.x = 둘레, UV.y = 꼭대기 0 → 테두리 1), 1 = 촉수 · 입팔 (board_world 의 _jelly_strands 메쉬: UV.x = 가닥 씨앗, UV.y = 뿌리 0 → 끝 1, UV2.x = 1 이면 입팔)
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

uniform int part = 0;
uniform vec3 tint : source_color = vec3(0.78, 0.9, 1.0);
uniform float glow = 1.0;
uniform float phase = 0.0;
uniform float swim = 1.6;     // 갓이 오므렸다 펴는 빠르기 (board_world 의 크기 맥동과 같은 박자)

varying float vt;
varying float varm;
varying float vseed;

void vertex() {
	vt = UV.y;
	varm = UV2.x;
	vseed = UV.x;
	if (part == 1) {
		// 끝으로 갈수록 크게, 뿌리부터 물결이 내려가듯 흔들림 + 갓이 오므릴 때 살짝 끌려 올라감
		float t = UV.y;
		float w = TIME * 1.1 + phase + vseed * 6.2831853;
		float amp = t * t * (varm > 0.5 ? 0.22 : 0.32);
		VERTEX.x += sin(w - t * 5.0) * amp;
		VERTEX.z += cos(w * 0.83 - t * 4.2 + 1.3) * amp;
		VERTEX.y += (0.5 + 0.5 * sin(TIME * swim + phase - 0.6)) * t * 0.12;
		if (varm > 0.5) {
			// 입팔: 주름진 커튼처럼 옆으로 물결
			VERTEX.x += sin(t * 26.0 + w * 2.0) * 0.025 * t;
		}
	}
}

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	if (part == 0) {
		// 갓: 가운데는 거의 안 보이고 가장자리만 은은하게 + 가는 방사형 관
		float canal = smoothstep(0.92, 1.0, abs(sin(UV.x * PI * 16.0)));
		float ring = smoothstep(0.78, 0.92, UV.y);                     // 갓 테두리 근육 띠
		float top = 1.0 - smoothstep(0.0, 0.35, UV.y);                 // 꼭대기는 살짝 더 두꺼워 보임
		ALBEDO = tint;
		ALPHA = clamp(0.05 + 0.55 * fres + 0.1 * canal * (1.0 - top) + 0.25 * ring + 0.08 * top, 0.0, 0.75);
		EMISSION = tint * (0.06 + 0.45 * fres + 0.12 * canal + 0.3 * ring) * glow;
		ROUGHNESS = 0.08;
		SPECULAR = 0.7;
	} else {
		float t = vt;
		float a;
		if (varm > 0.5) {
			// 입팔: 프릴 무늬가 있는 반투명 커튼
			float frill = 0.8 + 0.2 * sin(t * 24.0 + vseed * 20.0);   // (줄무늬가 사다리처럼 보이지 않게 약하게)
			a = 0.22 * frill * (1.0 - smoothstep(0.5, 1.0, t));
		} else {
			// 촉수: 아주 가는 실, 끝으로 갈수록 사라짐
			a = 0.5 * (1.0 - smoothstep(0.35, 1.0, t));
		}
		ALBEDO = mix(tint, vec3(1.0), 0.2);
		ALPHA = a;
		EMISSION = tint * (0.25 + 0.3 * (1.0 - t)) * glow;
		ROUGHNESS = 0.3;
	}
}
