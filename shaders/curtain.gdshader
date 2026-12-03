shader_type canvas_item;
// 경매장 벨벳 커튼: 세로 주름 (밝고 어두운 골) · 아래로 갈수록 살짝 모이고 · 안쪽 끝은 그늘
uniform vec4 dark : source_color = vec4(0.22, 0.015, 0.05, 1.0);
uniform vec4 light : source_color = vec4(0.66, 0.08, 0.15, 1.0);
uniform float folds = 4.5;
uniform bool flip = false;
uniform float valance = 0.0;   // 1 = 위 장식 휘장 (물결 모양 아랫단 + 금 술)

void fragment() {
	vec2 uv = UV;
	if (flip) { uv.x = 1.0 - uv.x; }
	if (valance > 0.5) {
		float edge = 0.62 + 0.3 * abs(sin(uv.x * 3.14159 * 6.0));
		if (uv.y > edge + 0.06) { discard; }
		float f = sin(uv.y * 18.0 + sin(uv.x * 40.0) * 0.3);
		vec3 c = mix(dark.rgb, light.rgb, 0.45 + 0.35 * f);
		c *= mix(1.1, 0.7, uv.y);
		// 금 술 띠
		float fringe = smoothstep(edge - 0.02, edge, uv.y) * (1.0 - smoothstep(edge + 0.04, edge + 0.06, uv.y));
		c = mix(c, vec3(0.95, 0.72, 0.3) * (0.8 + 0.2 * sin(uv.x * 400.0)), fringe);
		COLOR = vec4(c, 1.0);
	} else {
		float sway = sin(uv.y * 3.0 + uv.x * 2.0) * 0.08;
		float f = sin((uv.x + sway * (1.0 - uv.x)) * folds * 6.2831);
		float shade = pow(0.5 + 0.5 * f, 1.3);
		vec3 c = mix(dark.rgb, light.rgb, shade);
		c *= mix(0.78, 1.05, smoothstep(0.0, 0.35, uv.y));     // 위쪽은 휘장 그늘
		c *= mix(1.0, 0.62, smoothstep(0.7, 1.0, uv.x));       // 무대 쪽 끝 그늘
		c += vec3(0.08, 0.01, 0.02) * smoothstep(0.85, 1.0, shade);
		COLOR = vec4(c, 1.0);
	}
}
