shader_type spatial;
// 갈매기: 어깨와 손목 두 군데에서 꺾이는 날갯짓. 손목은 한 박자 늦게 따라옴. 몸은 날갯짓 반대로 살짝 오르내림
render_mode cull_disabled;
uniform float flap = 1.0;      // 0 활공 → 1 힘찬 날갯짓
uniform float speed = 8.0;
uniform float phase = 0.0;
const float WRIST = 0.33;
varying vec3 nv;

void vertex() {
	float t = TIME * speed + phase;
	// 활공할 때는 가끔씩만 몇 번 퍼덕임
	float burst = smoothstep(0.55, 0.85, sin(TIME * 0.45 + phase * 1.7));
	float amp = max(flap, burst * 0.75);
	float a1 = 0.1 + sin(t) * 0.55 * amp;
	float a2 = -0.14 + sin(t - 1.1) * 0.5 * amp;
	float r = UV.x;
	if (r > 0.0) {
		float r1 = min(r, WRIST);
		float r2 = max(r - WRIST, 0.0);
		float s = sign(UV.y);
		float nx = 0.05 + r1 * cos(a1) + r2 * cos(a1 + a2);
		float ny = r1 * sin(a1) + r2 * sin(a1 + a2);
		VERTEX.x = nx * s;
		VERTEX.y += ny;
		float a = r > WRIST ? a1 + a2 : a1;
		NORMAL = normalize(vec3(-sin(a) * s * sign(NORMAL.y), NORMAL.y * cos(a), NORMAL.z));
	}
	VERTEX.y -= sin(t) * 0.035 * amp;
	nv = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
	BACKLIGHT = COLOR.rgb * 0.25;        // 얇은 날개로 햇빛이 비침
	NORMAL = normalize(nv);
}
