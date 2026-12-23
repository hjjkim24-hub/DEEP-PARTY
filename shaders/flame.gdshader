shader_type spatial;
// 횃불 불꽃: 위로 흐르는 잡음으로 일렁이는 불. 세로로 선 채 카메라 쪽만 봄 (자리마다 박자가 다름)
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
varying float ph;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 x) {
	vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	ph = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453) * 20.0;
	vec3 to_cam = CAMERA_POSITION_WORLD - o;
	to_cam.y = 0.0;
	vec3 fz = normalize(to_cam + vec3(0.0001, 0.0, 0.0));
	vec3 fx = normalize(cross(vec3(0.0, 1.0, 0.0), fz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(fx, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(fz, 0.0), vec4(o, 1.0));
	VERTEX.x *= 1.0;
}

void fragment() {
	float y = 1.0 - UV.y;                 // 0 밑동 → 1 끝
	float x = (UV.x - 0.5) * 2.0;
	float t = TIME * 1.9 + ph;
	x += (noise(vec2(y * 3.0 - t * 1.6, ph)) - 0.5) * 0.9 * y;       // 끝으로 갈수록 흔들림
	float n = noise(vec2(x * 3.0 + ph, y * 3.4 - t * 2.2)) * 0.65 + noise(vec2(x * 7.0, y * 7.0 - t * 3.6)) * 0.35;
	float w = mix(0.16, 0.62, smoothstep(0.0, 0.22, y)) * pow(max(1.0 - y, 0.0), 0.75);
	float d = 1.0 - abs(x) / max(w, 0.001);
	float f = clamp(d * 1.25 + (n - 0.62) * 1.5 * (0.25 + y), 0.0, 1.0);
	vec3 c = mix(vec3(0.75, 0.08, 0.01), vec3(1.0, 0.34, 0.03), smoothstep(0.05, 0.4, f));
	c = mix(c, vec3(1.0, 0.74, 0.28), smoothstep(0.55, 1.0, f));
	ALBEDO = c * (0.85 + 0.55 * f);
	ALPHA = smoothstep(0.02, 0.35, f) * smoothstep(0.0, 0.06, y);
}
