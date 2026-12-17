shader_type spatial;
varying vec2 local_pos;
void vertex() {
	local_pos = VERTEX.xz;
}
void fragment() {
	float r = length(local_pos);
	float a = atan(local_pos.y, local_pos.x + 0.0001);
	float spread = abs(r - 1.95) + 0.045 * cos(a * 8.0 + TIME * 2.1);
	float wave = 0.5 + 0.5*sin(spread*27.0 - TIME*4.3);
	float glint = pow(wave, 6.0) * (1.0-smoothstep(0.0,1.3,spread));
	ALBEDO = mix(vec3(0.13,0.55,0.76),vec3(0.36,0.87,0.90),r*0.38) + glint*0.17;
	ROUGHNESS = 0.27;
	SPECULAR = 0.42;
}
