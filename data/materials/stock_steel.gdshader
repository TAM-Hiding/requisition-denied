shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 steel : source_color = vec4(0.40, 0.44, 0.45, 1.0);
uniform vec4 cut_steel : source_color = vec4(0.52, 0.56, 0.56, 1.0);
uniform vec4 oxidation : source_color = vec4(0.40, 0.27, 0.18, 1.0);
uniform mat4 mesh_to_piece;
uniform vec3 pattern_origin;
uniform bool cast_finish = false;

varying vec3 piece_point;
varying vec3 piece_normal;

float lattice(vec3 p) {
	vec3 q = fract(p * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yxz + 19.19);
	return fract((q.x + q.y) * q.z);
}

float value_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 x = mix(vec4(lattice(i), lattice(i + vec3(0, 1, 0)), lattice(i + vec3(0, 0, 1)), lattice(i + vec3(0, 1, 1))),
		vec4(lattice(i + vec3(1, 0, 0)), lattice(i + vec3(1, 1, 0)), lattice(i + vec3(1, 0, 1)), lattice(i + vec3(1, 1, 1))), f.x);
	return mix(mix(x.x, x.y, f.y), mix(x.z, x.w, f.y), f.z);
}

void vertex() {
	piece_point = (mesh_to_piece * vec4(VERTEX, 1.0)).xyz;
	piece_normal = mat3(mesh_to_piece) * NORMAL;
}

void fragment() {
	// Sample the untransformed piece in metres, including offsets of compound
	// flanges and cheeks. Assembly, camera and support positions are immaterial.
	vec3 p = piece_point * 4.2 + pattern_origin;
	float grain = value_noise(p);
	float patches = smoothstep(0.69, 0.84, grain * 0.80 + value_noise(p * 2.7) * 0.20);
	float cut = cast_finish ? 0.0 : smoothstep(0.85, 0.97, abs(normalize(piece_normal).x));
	vec3 base = mix(steel.rgb * (cast_finish ? 0.78 : 1.0), cut_steel.rgb, cut * 0.72);
	ALBEDO = mix(base * (0.95 + 0.10 * grain), oxidation.rgb, patches * (0.82 - 0.52 * cut));
	METALLIC = mix(cast_finish ? 0.22 : 0.31, 0.10, patches);
	ROUGHNESS = clamp((cast_finish ? 0.84 : 0.73) - cut * 0.09 + patches * 0.10, 0.0, 1.0);
	SPECULAR = 0.32;
}
