shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled, depth_draw_opaque;

// Screen-space pixel-scaled inverted-hull ink shell.
// Matches Jeepney Jam's Paint::INK: constant pixel width up to ink_distance,
// then thins smoothly so distant vehicles and buildings stay crisp.
uniform vec4 ink_color : source_color = vec4(0.035, 0.025, 0.03, 1.0);
uniform float ink_pixels = 2.2;
uniform float ink_distance = 28.0;

void vertex() {
	// Godot's shadows_disabled only stops receiving shadows, not casting them.
	// Skip directional (orthographic) shadow passes so screen-space inflated ink hulls
	// never bloat into the shadow map and cast phantom shadows on characters/props.
	if (PROJECTION_MATRIX[3][3] > 0.5) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		vec4 clip_pos = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
		vec3 view_n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec2 clip_n = normalize((PROJECTION_MATRIX * vec4(view_n, 0.0)).xy + vec2(1e-5, 0.0));
		float dist = max(clip_pos.w, 0.1);
		float dist_scale = min(1.0, ink_distance / dist);
		// Scale pixels relative to 800p design height
		float px = ink_pixels * (VIEWPORT_SIZE.y / 800.0) * dist_scale;
		vec2 offset = clip_n * (px * 2.0 / VIEWPORT_SIZE) * clip_pos.w;
		clip_pos.xy += offset;
		POSITION = clip_pos;
	}
}

void fragment() {
	ALBEDO = ink_color.rgb;
}
