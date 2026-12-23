shader_type spatial;
// 개울 · 폭포 물: UV.y 를 따라 흘러내림. 가파른 곳(COLOR.r)은 하얗게 부서지는 폭포, 평평한 곳은 맑은 초록빛 물.
// 가장자리는 투명하게 녹아 둑과 이어짐.
render_mode blend_mix, cull_disabled, depth_draw_opaque, specular_schlick_ggx;

uniform vec3 deep : source_color = vec3(0.08, 0.3, 0.32);
uniform vec3 shallow : source_color = vec3(0.28, 0.56, 0.52);
uniform vec3 foam : source_color = vec3(0.9, 0.95, 0.95);

varying float steep;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 x) {
	vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	steep = COLOR.r;
}

void fragment() {
	float spd = mix(0.6, 3.2, steep);
	vec2 uv = vec2(UV.x * 3.0, UV.y * 0.8 - TIME * spd);
	float n = noise(uv * vec2(2.0, 1.2)) * 0.6 + noise(uv * vec2(5.0, 3.0) + 3.0) * 0.4;
	float across = abs(UV.x - 0.5) * 2.0;
	vec3 c = mix(deep, shallow, smoothstep(0.9, 0.3, across) * 0.6 + n * 0.3);
	// 잔물결 하얀 줄 · 폭포 물보라
	float streak = smoothstep(0.62, 0.8, noise(vec2(UV.x * 9.0, UV.y * 2.5 - TIME * spd * 2.0)));
	float f = clamp(streak * (0.3 + steep * 0.9) + steep * (0.45 + 0.45 * n), 0.0, 1.0);      // 폭포는 거의 하얗게 부서짐
	// 폭포: 가는 물줄기 여러 가닥이 서로 다른 속도로 떨어짐 (납작한 리본처럼 보이지 않게)
	float s1 = noise(vec2(UV.x * 16.0, UV.y * 0.9 - TIME * 4.2));
	float s2 = noise(vec2(UV.x * 34.0 + 7.0, UV.y * 1.7 - TIME * 6.0));
	float s3 = noise(vec2(UV.x * 7.0 + 3.0, UV.y * 0.5 - TIME * 2.8));
	float strand = s1 * 0.45 + s2 * 0.3 + s3 * 0.25;
	f = mix(f, smoothstep(0.24, 0.62, strand), steep);
	c = mix(c, foam, f);
	EMISSION = foam * f * steep * 0.16;        // 물보라는 그늘에서도 하얗게
	ALBEDO = c;
	ROUGHNESS = mix(0.05, 0.5, f);
	SPECULAR = 0.6;
	NORMAL_MAP = normalize(vec3(n - 0.5, noise(uv * 3.0 + 9.0) - 0.5, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.6;
	float ragged = across + (strand - 0.45) * 0.7 * steep;            // 폭포 가장자리는 들쭉날쭉
	ALPHA = (1.0 - smoothstep(0.75, 1.0, ragged)) * mix(0.82, 0.97, f);
}
