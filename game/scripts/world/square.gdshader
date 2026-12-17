shader_type spatial;
render_mode diffuse_burley, specular_disabled;
varying vec2 ground;
void vertex() {
	ground = VERTEX.xz;
}
void fragment() {
	// Staggered limestone pavers with anti-aliased grout and a cut stone lip.
	vec2 p = ground * vec2(0.82, 1.45);
	p.x += 0.5 * mod(floor(p.y), 2.0);
	vec2 edge = abs(fract(p) - 0.5);
	float d = min((0.5-edge.x)*1.22, (0.5-edge.y)*0.69);
	float aa = max(fwidth(d), 0.003);
	float border = smoothstep(0.002-aa, 0.012+aa, d);
	float tile = fract(52.982 * fract(dot(floor(p),vec2(0.06711,0.00583))));
	float r = length(ground);
	float band = 1.0 - smoothstep(0.055,0.08,abs(r-3.85));
	vec3 stone = mix(vec3(0.78,0.71,0.62),vec3(0.94,0.88,0.77),tile);
	stone = mix(stone, vec3(0.67,0.50,0.34), band);
	float ao = mix(0.70,1.0,smoothstep(2.8,3.55,r));
	ALBEDO = stone * 0.90 * ao * (0.77+0.23*border) * (0.98 + 0.04 * COLOR.r);
	ROUGHNESS = 0.87;
}
