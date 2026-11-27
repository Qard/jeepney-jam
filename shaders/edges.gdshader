shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, blend_mix, fog_disabled;

// Screen-space inner comic ink lines (contours + 50-degree surface creases),
// matching Jeepney Jam's Paint::EDGES (contour_pixels=1.5, crease_pixels=1.1, distance=60m).
// Uses ONLY the hardware depth texture (zero extra G-buffer), so it runs cleanly on Mobile Metal!
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 ink_color : source_color = vec4(0.035, 0.025, 0.03, 1.0);
uniform float contour_pixels = 1.5;
uniform float crease_pixels = 1.1;
uniform float max_distance = 60.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

vec3 view_pos_at(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 clip = vec4(uv * 2.0 - 1.0, d * 2.0 - 1.0, 1.0);
#else
	vec4 clip = vec4(uv * 2.0 - 1.0, d, 1.0);
#endif
	vec4 vp = inv_proj * clip;
	return vp.xyz / vp.w;
}

void fragment() {
	float d0 = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Standard OpenGL/WebGL2 depth: sky / far plane has depth ~1.0
	if (d0 >= 0.9999) {
		discard;
	}
#else
	// Reverse-Z in Vulkan/Metal: sky / far plane has depth ~0.0
	if (d0 <= 0.0001) {
		discard;
	}
#endif
	vec3 p0 = view_pos_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	float dist = -p0.z;
	if (dist > max_distance) {
		discard;
	}

	float scale = VIEWPORT_SIZE.y / 800.0;
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec2 off_c = px * max(contour_pixels * scale, 1.0);

	vec3 pL = view_pos_at(SCREEN_UV - vec2(off_c.x, 0.0), INV_PROJECTION_MATRIX);
	vec3 pR = view_pos_at(SCREEN_UV + vec2(off_c.x, 0.0), INV_PROJECTION_MATRIX);
	vec3 pD = view_pos_at(SCREEN_UV - vec2(0.0, off_c.y), INV_PROJECTION_MATRIX);
	vec3 pU = view_pos_at(SCREEN_UV + vec2(0.0, off_c.y), INV_PROJECTION_MATRIX);

	// Depth contour: detect jump where one surface passes in front of another
	float z0 = -p0.z;
	float dz_x = max(abs((-pL.z) - z0), abs((-pR.z) - z0));
	float dz_y = max(abs((-pD.z) - z0), abs((-pU.z) - z0));
	// Expected planar slope from the smaller side
	float slope_x = min(abs((-pL.z) - z0), abs((-pR.z) - z0));
	float slope_y = min(abs((-pD.z) - z0), abs((-pU.z) - z0));
	float step_thresh = 0.015 * z0 + 0.03;
	float contour = smoothstep(step_thresh, step_thresh * 2.2, max(dz_x - slope_x * 1.6, dz_y - slope_y * 1.6));

	// Crease: angle between reconstructed left/right and down/up tangent planes (~50 deg threshold)
	vec3 n_rd = normalize(cross(pR - p0, pU - p0));
	vec3 n_lu = normalize(cross(pL - p0, pD - p0));
	float ndot = dot(n_rd, n_lu);
	float crease = smoothstep(0.64, 0.42, ndot) * (1.0 - smoothstep(28.0, 52.0, dist));

	float fade = 1.0 - smoothstep(max_distance * 0.65, max_distance, dist);
	float edge = clamp(max(contour, crease * 0.78), 0.0, 1.0) * fade;
	if (edge < 0.08) {
		discard;
	}
	ALBEDO = ink_color.rgb;
	ALPHA = edge * 0.92;
}
