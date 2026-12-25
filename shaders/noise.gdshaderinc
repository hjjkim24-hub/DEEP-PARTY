// 빠른 값 잡음: 난수가 담긴 256×256 그림을 한 번 읽어서 씀 (픽셀마다 난수를 계산하던 것보다 훨씬 가벼움, 생김새는 같음)
//   R = 난수, G = 같은 난수를 (37, 17) 만큼 민 것 → 3D 잡음도 한 번만 읽으면 됨
global uniform sampler2D noise_lut : repeat_enable, filter_linear;

float lut2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(noise_lut, (i + f + 0.5) / 256.0, 0.0).r;
}

float lut3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	vec2 rg = textureLod(noise_lut, (i.xy + vec2(37.0, 17.0) * i.z + f.xy + 0.5) / 256.0, 0.0).rg;
	return mix(rg.x, rg.y, f.z);
}
