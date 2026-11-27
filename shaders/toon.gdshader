shader_type spatial;
render_mode cull_back, depth_draw_opaque, ambient_light_disabled;

// Faithful 1-to-1 port of Jeepney Jam's ramp_core.glsl + toon_core.glsl.
// Uses ambient_light_disabled so ambient + fill + sun all run through the exact
// cel-shading hue-shift (toon_shade) and comic halftone shadow dots!
uniform sampler2D wear_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float uniform_wear = 0.5;
uniform int uniform_finish = 0;
uniform bool use_vertex_code = true;

// Lighting mood uniforms synced from Main._apply_mood() (linear RGB)
uniform vec3 ambient_color : source_color = vec3(0.541, 0.522, 0.565);
uniform vec3 fill_dir = vec3(0.5, 0.3, -0.6);
uniform vec3 fill_color : source_color = vec3(0.624, 0.784, 1.0);
uniform float fill_power = 0.18;
uniform float night_glow = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_color;
varying float v_wear;
varying flat int v_finish;

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 srgb_to_lin(vec3 c) {
	vec3 a = max(c, vec3(0.0));
	return mix(a / 12.92, pow((a + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), a));
}
vec3 lin_to_srgb(vec3 c) {
	vec3 a = max(c, vec3(0.0));
	return mix(a * 12.92, 1.055 * pow(a, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), a));
}
#endif

float halftone(vec2 frag, float darkness, float scale) {
	vec2 cell = frag / scale;
	vec2 rotated = vec2(cell.x * 0.7071 - cell.y * 0.7071, cell.x * 0.7071 + cell.y * 0.7071);
	float d = length(fract(rotated) - 0.5);
	return step(d, darkness * 0.62);
}

float detail_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float detail_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(detail_hash(i), detail_hash(i + vec2(1.0, 0.0)), u.x),
		mix(detail_hash(i + vec2(0.0, 1.0)), detail_hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float toon_softness(int finish) {
	if (finish == 4) return 0.1;
	if (finish == 6 || finish == 3) return 0.035;
	if (finish == 5 || finish == 0 || finish == 8) return 0.02;
	return 0.004;
}

float toon_band(int finish, float lit) {
	float s = toon_softness(finish);
	return 0.62 * smoothstep(0.08 - s, 0.08 + s, lit) + 0.38 * smoothstep(0.42 - s, 0.42 + s, lit);
}

vec3 toon_shade_tint(int finish) {
	if (finish == 4) return vec3(1.16, 0.86, 0.86);
	if (finish == 5) return vec3(1.08, 0.94, 0.86);
	if (finish == 9) return vec3(1.04, 0.90, 1.10);
	if (finish == 1 || finish == 2) return vec3(0.86, 0.96, 1.22);
	if (finish == 3) return vec3(0.94, 0.88, 1.22);
	return vec3(0.90, 0.92, 1.20);
}

vec3 toon_shade(int finish, float band) {
	return mix(toon_shade_tint(finish), vec3(1.0), band);
}

vec3 surface_detail(int finish, vec2 plane, vec3 world, float wall, float fine, float wear) {
	float m = 1.0;
	vec3 tint_shift = vec3(1.0);
	if (finish == 6) {
		m *= 1.0 + (detail_noise(plane * 22.0) - 0.5) * 0.14 * fine;
		m *= 1.0 + (detail_noise(plane * 0.7 + 4.0) - 0.5) * 0.22;
		float patch_area = step(0.68, detail_noise(floor(plane * 1.6) + 11.0));
		m *= 1.0 - 0.07 * patch_area;
		float crack = smoothstep(0.018, 0.0, abs(detail_noise(plane * 1.4 + 7.0) - 0.5)) * step(0.55, detail_noise(plane * 0.35 + 2.0));
		m *= 1.0 - 0.38 * crack * fine;
	} else if (finish == 0) {
		m *= 1.0 + (detail_noise(vec2(plane.x * 2.0, plane.y * 18.0)) - 0.5) * 0.1 * fine;
		tint_shift = mix(vec3(1.0), vec3(1.06, 1.04, 0.98), smoothstep(0.55, 0.8, detail_noise(plane * 0.9 + 3.0)));
	} else if (finish == 5) {
		float grain = sin((plane.y + detail_noise(plane * vec2(0.8, 4.0)) * 0.6) * 55.0);
		m *= 1.0 + grain * 0.07 * fine;
		float seam = smoothstep(0.03, 0.0, abs(fract(plane.x * 3.5) - 0.5) - 0.47);
		m *= 1.0 - 0.3 * seam * fine;
	} else if (finish == 1) {
		m *= 1.0 + sin(plane.x * 26.0) * 0.09 * fine;
		m *= 1.0 + (detail_noise(plane * 3.0) - 0.5) * 0.12;
	} else if (finish == 3) {
		m *= 1.0 + sin(plane.x * 140.0) * sin(plane.y * 140.0) * 0.06 * fine;
		m *= 1.0 + (detail_noise(plane * 2.5) - 0.5) * 0.12;
	} else if (finish == 7) {
		m *= 1.0 + (detail_noise(vec2(plane.x * 6.0, plane.y * 0.8)) - 0.5) * 0.3;
	} else if (finish == 8) {
		m *= 1.0 - 0.1 * smoothstep(0.7, 0.9, detail_noise(plane * 9.0)) * fine;
	}
	if (finish != 4) {
		float streak = smoothstep(0.45, 0.85, detail_noise(vec2(plane.x * 2.6, world.y * 0.22)));
		m *= 1.0 - 0.16 * streak * wall * (0.5 + wear);
		m *= 1.0 - 0.22 * wall * smoothstep(0.7, 0.0, world.y);
	}
	return tint_shift * m;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_color = COLOR;
	if (use_vertex_code) {
		int code = int(COLOR.a * 64.0 + 0.5);
		v_finish = code / 5;
		v_wear = float(code - v_finish * 5) / 4.0;
	} else {
		v_finish = uniform_finish;
		v_wear = uniform_wear;
	}
}

void fragment() {
	float wear = v_wear;
	int finish = v_finish;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 albedo = use_vertex_code ? v_color.rgb : srgb_to_lin(tint.rgb);
#else
	vec3 albedo = use_vertex_code ? v_color.rgb : tint.rgb;
#endif
	vec4 marks = texture(wear_tex, UV);
	float bare = 0.0;
	float rust = 0.0;
	float grime = marks.b * wear;
	if (finish == 0 || finish == 5 || finish == 8) {
		float chip = smoothstep(0.86 - 0.2 * wear, 0.88 - 0.2 * wear, marks.r) * step(0.01, wear);
		vec3 under = finish == 5 ? albedo * 0.55 : (finish == 8 ? albedo * 1.25 : vec3(0.58, 0.60, 0.58));
		albedo = mix(albedo, under, chip);
		bare = finish == 0 ? chip : 0.0;
		rust = finish == 0 ? smoothstep(0.62, 0.78, marks.g) * wear * (0.4 + chip) : 0.0;
	} else if (finish == 1) {
		rust = smoothstep(0.55, 0.75, marks.g) * wear;
		bare = 1.0;
	} else if (finish == 6) {
		float flake = smoothstep(0.84 - 0.18 * wear, 0.86 - 0.18 * wear, marks.r);
		albedo = mix(albedo, albedo * vec3(0.78, 0.76, 0.72), flake);
	} else if (finish == 2) {
		albedo = mix(albedo, albedo * vec3(1.05, 1.0, 0.85), marks.g * 0.5);
	}
	albedo = mix(albedo, vec3(0.48, 0.20, 0.08), clamp(rust, 0.0, 1.0) * 0.85);
	albedo *= 1.0 - 0.3 * clamp(grime, 0.0, 1.0);
	if (finish != 4 && finish != 7) {
		float scratch = smoothstep(0.86, 0.9, marks.a) * wear;
		albedo = mix(albedo, albedo * 0.55, scratch);
	}
	vec3 n = normalize(v_world_normal);
	if (!FRONT_FACING) n = -n;
	vec3 an = abs(n);
	vec2 plane = an.y > 0.7 ? v_world_pos.xz : (an.x > an.z ? v_world_pos.zy : v_world_pos.xy);
	float eye_dist = length(CAMERA_POSITION_WORLD - v_world_pos);
	float fine = smoothstep(28.0, 6.0, eye_dist);
	albedo *= surface_detail(finish, plane, v_world_pos, smoothstep(0.6, 0.2, an.y), fine, wear);

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = lin_to_srgb(albedo);
#else
	ALBEDO = albedo;
#endif
	if (finish == 10) {
		float emit_str = wear < 0.12 ? 2.1 : (wear < 0.38 ? 1.85 * night_glow : (wear < 0.65 ? 1.12 * night_glow : 0.72 * night_glow));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		EMISSION = lin_to_srgb(v_color.rgb * emit_str);
#else
		EMISSION = v_color.rgb * emit_str;
#endif
	} else {
		EMISSION = vec3(0.0);
	}
	float shine_out = finish == 2 ? 1.0 : ((finish == 7 || finish == 10) ? 0.9 : bare * (1.0 - clamp(rust, 0.0, 1.0)) * 0.8 + (finish == 8 ? 0.35 : 0.0));
	ROUGHNESS = 1.0 - clamp(shine_out, 0.0, 1.0);
	METALLIC = 0.0;
}

void light() {
	float lit = max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION;
	float sun_band = toon_band(v_finish, lit);
	vec3 fill_view = normalize((VIEW_MATRIX * vec4(normalize(fill_dir), 0.0)).xyz);
	float fill_band = toon_band(v_finish, max(dot(NORMAL, fill_view), 0.0));

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 amb_c = srgb_to_lin(ambient_color);
	vec3 fill_c = srgb_to_lin(fill_color);
#else
	vec3 amb_c = ambient_color;
	vec3 fill_c = fill_color;
#endif

	vec3 total_light = amb_c + LIGHT_COLOR * sun_band + (fill_c * fill_power) * fill_band;

	vec3 h = normalize(LIGHT + VIEW);
	float spec = pow(max(dot(NORMAL, h), 0.0), v_finish == 2 ? 24.0 : 60.0);
	float shine = 1.0 - ROUGHNESS;
	vec3 highlight = LIGHT_COLOR * step(0.55, spec) * shine * step(0.5, sun_band);
	vec3 h_fill = normalize(fill_view + VIEW);
	float spec_f = pow(max(dot(NORMAL, h_fill), 0.0), v_finish == 2 ? 24.0 : 60.0);
	highlight += (fill_c * fill_power) * step(0.55, spec_f) * shine;

	vec3 rgb = ALBEDO * total_light * toon_shade(v_finish, sun_band) + highlight * 0.55;
	if (v_finish == 2) {
		vec3 refl_world = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		float cband = smoothstep(-0.05, 0.05, refl_world.y);
		rgb = mix(ALBEDO * vec3(0.32, 0.30, 0.34), ALBEDO * vec3(1.25, 1.2, 1.1), cband) * (0.6 + 0.4 * sun_band) + highlight;
	}
	float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	rgb += vec3(1.0, 0.78, 0.45) * step(0.45, rim) * 0.18 * (v_finish == 4 ? 1.4 : 1.0) * sun_band;

	float shade = 1.0 - sun_band;
	float grime = texture(wear_tex, UV).b * v_wear;
	float dots = halftone(FRAGCOORD.xy, shade * (0.55 + 0.6 * clamp(grime, 0.0, 1.0)), 5.0);
	rgb *= 1.0 - 0.28 * dots * shade;

	DIFFUSE_LIGHT = rgb;
	SPECULAR_LIGHT = vec3(0.0);
}
