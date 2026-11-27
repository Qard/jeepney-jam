shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, ambient_light_disabled;

// Faithful port of Jeepney Jam's hair_core.glsl for alpha-tested hair cards.
uniform sampler2D strands_tex : filter_linear_mipmap, repeat_disable;
uniform float tex_height = 256.0;
uniform vec3 ambient_color : source_color = vec3(0.541, 0.522, 0.565);
uniform vec3 fill_dir = vec3(0.5, 0.3, -0.6);
uniform vec3 fill_color : source_color = vec3(0.624, 0.784, 1.0);
uniform float fill_power = 0.18;
uniform vec4 hair_color : source_color = vec4(0.08, 0.06, 0.05, 1.0);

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

float hair_halftone(vec2 frag, float darkness, float scale) {
	vec2 cell = frag / scale;
	vec2 rotated = vec2(cell.x * 0.7071 - cell.y * 0.7071, cell.x * 0.7071 + cell.y * 0.7071);
	float d = length(fract(rotated) - 0.5);
	return step(d, darkness * 0.62);
}

void fragment() {
	vec4 strands = texture(strands_tex, UV);
	vec2 dudx = dFdx(UV);
	vec2 dudy = dFdy(UV);
	float footprint = sqrt(max(dot(dudx, dudx), dot(dudy, dudy))) * tex_height;
	float cut = mix(0.5, 0.2, smoothstep(1.5, 6.0, footprint));
	if (strands.a < cut) {
		discard;
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 albedo = srgb_to_lin(hair_color.rgb) * (0.7 + 0.6 * strands.g);
#else
	vec3 albedo = hair_color.rgb * (0.7 + 0.6 * strands.g);
#endif
	albedo *= mix(0.55, 1.0, smoothstep(0.0, 0.35, strands.r));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO = lin_to_srgb(albedo);
#else
	ALBEDO = albedo;
#endif
	ROUGHNESS = strands.b;
	METALLIC = 0.0;
}

void light() {
	float lit = max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION;
	float band = 0.62 * smoothstep(0.076, 0.084, lit) + 0.38 * smoothstep(0.416, 0.424, lit);
	vec3 fill_view = normalize((VIEW_MATRIX * vec4(normalize(fill_dir), 0.0)).xyz);
	float fill_band = 0.62 * smoothstep(0.076, 0.084, max(dot(NORMAL, fill_view), 0.0));
	vec3 shade_tint = mix(vec3(1.04, 0.90, 1.10), vec3(1.0), band);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 amb_c = srgb_to_lin(ambient_color);
	vec3 fill_c = srgb_to_lin(fill_color);
#else
	vec3 amb_c = ambient_color;
	vec3 fill_c = fill_color;
#endif
	vec3 rgb = ALBEDO * (amb_c + LIGHT_COLOR * band + (fill_c * fill_power) * fill_band) * shade_tint;
	vec3 n = NORMAL;
	vec3 strand = normalize(vec3(0.0, -1.0, 0.0) - n * -n.y + vec3(1e-4, 0.0, 0.0));
	vec3 shifted = normalize(strand + n * ((ROUGHNESS - 0.5) * 0.5 - 0.1));
	vec3 h = normalize(LIGHT + VIEW);
	float th = dot(shifted, h);
	float kk = pow(max(1.0 - th * th, 0.0), 90.0);
	vec3 highlight = LIGHT_COLOR * (ALBEDO * 1.6 + 0.07) * smoothstep(0.5, 0.6, kk) * 0.44 * step(0.5, band);
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	rgb += vec3(1.0, 0.78, 0.45) * step(0.45, rim) * 0.18 * band + highlight;
	float shade = 1.0 - band;
	float dots = hair_halftone(FRAGCOORD.xy, shade * 0.55, 5.0);
	rgb *= 1.0 - 0.28 * dots * shade;
	DIFFUSE_LIGHT = rgb;
	SPECULAR_LIGHT = vec3(0.0);
}
