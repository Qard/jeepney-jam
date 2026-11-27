shader_type spatial;
render_mode cull_back, depth_draw_opaque, ambient_light_disabled;

// Faithful 1-to-1 port of Jeepney Jam's person_core.glsl with full cel-shaded
// ambient + fill + sun lighting and comic halftone shadow dots!
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_disable;
uniform float bump_scale = 1.5;
uniform float atlas_width = 512.0;
// Slot: 0=skin, 1=shirt, 2=pants, 3=shoes, 4=hair, 5=accent, 6=fixed
uniform int color_slot = 0;
uniform vec4 fixed_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform int finish_code = 4;

uniform vec3 ambient_color : source_color = vec3(0.541, 0.522, 0.565);
uniform vec3 fill_dir = vec3(0.5, 0.3, -0.6);
uniform vec3 fill_color : source_color = vec3(0.624, 0.784, 1.0);
uniform float fill_power = 0.18;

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

float person_halftone(vec2 frag, float darkness, float scale) {
	vec2 cell = frag / scale;
	vec2 rotated = vec2(cell.x * 0.7071 - cell.y * 0.7071, cell.x * 0.7071 + cell.y * 0.7071);
	float d = length(fract(rotated) - 0.5);
	return step(d, darkness * 0.62);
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

void fragment() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 albedo = srgb_to_lin(fixed_color.rgb);
#else
	vec3 albedo = fixed_color.rgb;
#endif

	bool is_skin = (finish_code == 4);
	vec4 detail = texture(detail_tex, UV);
	vec2 dudx = dFdx(UV);
	vec2 dudy = dFdy(UV);
	float footprint = sqrt(max(dot(dudx, dudx), dot(dudy, dudy))) * atlas_width;
	float near_f = 1.0 - smoothstep(1.0, 2.5, footprint);
	float ao = mix(1.0, detail.g, 0.35 + 0.65 * near_f);

	if (is_skin) {
		float red = detail.b;
		vec3 tone = mix(vec3(1.0, 0.80, 0.78), vec3(0.92, 0.62, 0.60), smoothstep(0.35, 0.95, red));
		albedo *= mix(vec3(1.0), tone, clamp(red * 1.6, 0.0, 1.0));
	}
	albedo *= 0.82 + 0.18 * ao;
	albedo = mix(albedo, vec3(0.020, 0.012, 0.010), detail.a);

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = lin_to_srgb(albedo);
#else
	ALBEDO = albedo;
#endif
	ROUGHNESS = ao;
	METALLIC = 0.0;
}

void light() {
	bool is_skin = (finish_code == 4);
	bool is_hair = (finish_code == 9);
	float att = is_skin ? mix(1.0, ATTENUATION, 0.3) : ATTENUATION;
	float lit = max(dot(NORMAL, LIGHT), 0.0) * att;
	float band = toon_band(finish_code, lit);
	vec3 fill_view = normalize((VIEW_MATRIX * vec4(normalize(fill_dir), 0.0)).xyz);
	float fill_band = toon_band(finish_code, max(dot(NORMAL, fill_view), 0.0));

	float direct = band * (0.85 + 0.15 * ROUGHNESS);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 amb_c = srgb_to_lin(ambient_color);
	vec3 fill_c = srgb_to_lin(fill_color);
#else
	vec3 amb_c = ambient_color;
	vec3 fill_c = fill_color;
#endif
	vec3 total_light = amb_c * (0.82 + 0.18 * ROUGHNESS) + LIGHT_COLOR * direct + (fill_c * fill_power) * fill_band;
	vec3 shade_tint = mix(toon_shade_tint(finish_code), vec3(1.0), band);
	vec3 rgb = ALBEDO * total_light * shade_tint;

	vec3 h = normalize(LIGHT + VIEW);
	float nh = max(dot(NORMAL, h), 0.0);
	vec3 highlight = vec3(0.0);
	if (is_skin) {
		vec4 detail = texture(detail_tex, UV);
		float terminator = smoothstep(0.0, 0.1, lit) * (1.0 - smoothstep(0.1, 0.34, lit));
		rgb += ALBEDO * LIGHT_COLOR * vec3(0.55, 0.16, 0.08) * terminator * 0.55;
		float lips = smoothstep(0.7, 0.95, detail.b);
		highlight = LIGHT_COLOR * (pow(nh, 12.0) * 0.07 + step(0.6, pow(nh, 48.0)) * lips * 0.5) * step(0.5, band) * 0.55;
	} else if (is_hair) {
		vec4 detail = texture(detail_tex, UV);
		vec3 n = NORMAL;
		vec3 strand = vec3(0.0, 1.0, 0.0) - n * n.y;
		strand = strand + (1.0 - min(dot(strand, strand) * 25.0, 1.0)) * cross(n, vec3(1.0, 0.0, 0.0));
		strand = normalize(strand + n * (detail.r - 0.5) * 1.2);
		float th = dot(strand, h);
		float kk = pow(max(1.0 - th * th, 0.0), 90.0);
		highlight = LIGHT_COLOR * (ALBEDO * 1.6 + 0.07) * smoothstep(0.5, 0.6, kk) * 0.44 * step(0.5, band);
	} else {
		float spec = pow(nh, 60.0);
		float shine = finish_code == 8 ? 0.35 : (finish_code == 2 ? 1.0 : (finish_code == 1 ? 0.8 : 0.0));
		highlight = LIGHT_COLOR * step(0.55, spec) * shine * step(0.5, band) * 0.55;
	}

	float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0);
	rgb += vec3(1.0, 0.78, 0.45) * step(0.45, rim) * 0.18 * (is_skin ? 1.4 : 1.0) * band + highlight;

	float shade = 1.0 - band;
	float dots = person_halftone(FRAGCOORD.xy, shade * 0.55, 5.0);
	rgb *= 1.0 - 0.28 * dots * shade;

	DIFFUSE_LIGHT = rgb;
	SPECULAR_LIGHT = vec3(0.0);
}
