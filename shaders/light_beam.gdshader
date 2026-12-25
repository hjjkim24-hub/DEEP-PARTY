shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// 등대 빛기둥: 등불 쪽은 진하고 멀수록 옅어지다 사라짐 · 옆 가장자리도 부드럽게 (끝에 동그란 판이 보이지 않게)
//   원기둥 메시(좁은 쪽 = +y)에 씌움

uniform vec3 col : source_color = vec3(1.0, 0.9, 0.62);
uniform float strength = 0.1;
uniform float half_len = 8.0;

varying float along;

void vertex() {
	along = clamp(0.5 - VERTEX.y / (half_len * 2.0), 0.0, 1.0);
}

void fragment() {
	// 거듭제곱(pow) 대신 곱셈만: pow 는 0 이나 음수에서 그래픽카드에 따라 값이 깨져 검은 고리가 생김
	float d = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float r = clamp(1.0 - along, 0.0, 1.0);
	float a = clamp(strength * d * d * r * r * smoothstep(0.0, 0.04, along), 0.0, 1.0);
	if (a < 0.0015) {
		discard;
	}
	ALBEDO = col;
	ALPHA = a;
}
