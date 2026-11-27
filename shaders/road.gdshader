shader_type spatial;
render_mode cull_back, depth_draw_opaque, ambient_light_disabled;

// Faithful port of Jeepney Jam's road_core.glsl.
// UV = (lateral metres from centreline, distance s along the road).
uniform vec4 tint : source_color = vec4(0.365, 0.353, 0.361, 1.0);
uniform vec3 ambient_color : source_color = vec3(0.541, 0.522, 0.565);
uniform vec3 fill_dir = vec3(0.5, 0.3, -0.6);
uniform vec3 fill_color : source_color = vec3(0.624, 0.784, 1.0);
uniform float fill_power = 0.18;
uniform float night_glow = 0.0;
uniform int road_style = 0; // 0 = Barangay, 1 = Coastal, 2 = Makati/BGC
uniform float road_half_width = 5.25;

varying vec3 v_world_pos;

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

float r_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 r_hash2(vec2 p) { return vec2(r_hash(p), r_hash(p + vec2(17.3, 41.9))); }
float r_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(r_hash(i), r_hash(i + vec2(1.0, 0.0)), u.x),
	           mix(r_hash(i + vec2(0.0, 1.0)), r_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float box_dist(vec2 p, vec2 c, vec2 b) {
	vec2 d = abs(p - c) - b;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
}

float ink_line(float x, float w, float aa) {
	return (1.0 - smoothstep(w - aa, w + aa, x)) * min(1.0, w / aa);
}

float road_dots(vec2 frag, float amount) {
	vec2 cell = frag / 5.0;
	vec2 r = vec2(cell.x - cell.y, cell.x + cell.y) * 0.7071;
	return step(length(fract(r) - 0.5), 0.6 * sqrt(clamp(amount, 0.0, 1.0)));
}

float cell_edges(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float first = 8.0;
	float second = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 q = o + 0.15 + 0.7 * r_hash2(i + o) - f;
			float d = dot(q, q);
			if (d < first) { second = first; first = d; }
			else if (d < second) { second = d; }
		}
	}
	return sqrt(second) - sqrt(first);
}

vec4 road_albedo(vec2 p, vec3 base, float d, vec2 frag) {
	p.y = p.y - floor(p.y / 840.0) * 840.0;
	float fine = 1.0 - smoothstep(5.0, 16.0, d);
	float mid = 1.0 - smoothstep(16.0, 55.0, d);
	float far_f = 1.0 - smoothstep(45.0, 120.0, d);
	float aa = 0.003 + 0.0035 * d;
	float ax = abs(p.x);
	float side = p.x < 0.0 ? -1.0 : 1.0;
	float gloss = 0.0;

	// Blotchy cel-banded asphalt base
	float blot = r_noise(p * vec2(0.3, 0.18)) * 0.6 + r_noise(p * 0.9 + 5.0) * 0.4;
	float tone = mix(blot, floor(blot * 4.0) / 4.0, 0.7);
	vec3 col = base * (0.84 + 0.26 * tone);

	// Polished tyre tracks
	float track = max(1.0 - smoothstep(0.18, 0.45, abs(ax - 1.85)), 1.0 - smoothstep(0.18, 0.45, abs(ax - 3.35)));
	track *= 0.65 + 0.35 * r_noise(vec2(p.x * 2.0, p.y * 0.12));
	col = mix(col, base * vec3(0.74, 0.74, 0.78), track * 0.6);
	gloss += track * 0.35;

	// Aggregate stones
	vec2 gp = p * 13.0;
	vec2 gi = floor(gp);
	vec2 gf = fract(gp) - 0.5 - (r_hash2(gi) - 0.5) * 0.45;
	float stone = step(length(gf), 0.17 + 0.12 * r_hash(gi + 3.0));
	float pick = r_hash(gi + 11.0);
	float grit = fine * (1.0 - 0.7 * track);
	col *= 1.0 + grit * stone * (pick > 0.6 ? 0.28 : (pick < 0.3 ? -0.3 : 0.0));
	col *= 1.0 + (r_noise(p * 7.0) - 0.5) * 0.14 * fine;

	float hw = max(road_half_width, 4.5);
	float grit_scale = road_style == 2 ? 0.32 : (road_style == 1 ? 0.65 : 1.0);

	// Repaired patches (fewer in clean Makati/BGC)
	vec2 cs = vec2(3.0, 8.0);
	vec2 pc = floor(p / cs);
	vec2 lp = p - pc * cs;
	float has = step(road_style == 2 ? 0.92 : 0.7, r_hash(pc + 3.1));
	vec2 half_ = vec2(0.45 + 0.8 * r_hash(pc + 9.0), 0.7 + 2.2 * r_hash(pc + 4.0));
	float pd = box_dist(lp, cs * 0.5 + (r_hash2(pc) - 0.5) * vec2(0.6, 1.6), half_);
	pd += (r_noise(lp * 4.0 + pc) - 0.5) * 0.06;
	float fresh = step(0.5, r_hash(pc + 21.0));
	vec3 patch_col = fresh > 0.5 ? base * vec3(0.58, 0.59, 0.65) : base * vec3(1.2, 1.17, 1.1);
	patch_col *= 0.95 + 0.1 * r_noise(lp * 5.0);
	col = mix(col, patch_col, has * step(pd, 0.0));
	float seam = has * ink_line(abs(pd), 0.045, aa) * far_f;
	col = mix(col, base * 0.32, seam * 0.85);
	gloss += seam * 0.6;

	// Utility trench (Barangay only)
	if (road_style == 0) {
		float tc = floor(p.y / 40.0);
		float trench = step(0.62, r_hash(vec2(tc, 7.0)));
		float tx = (r_hash(vec2(tc, 8.0)) - 0.5) * 6.0;
		float ty = tc * 40.0 + 6.0 + 10.0 * r_hash(vec2(tc, 9.0));
		float td = box_dist(p, vec2(tx, ty + 9.0), vec2(0.32, 9.0 + 6.0 * r_hash(vec2(tc, 10.0))));
		col = mix(col, base * vec3(0.62, 0.63, 0.68) * (0.95 + 0.1 * r_noise(p * 6.0)), trench * step(td, 0.0));
		col = mix(col, base * 0.3, trench * ink_line(abs(td), 0.04, aa) * far_f * 0.85);
	}

	// Cracks and glossy tar snakes
	float field = abs(r_noise(p * vec2(1.1, 0.45) + 13.0) - 0.5);
	float crack_zone = smoothstep(0.52, 0.62, r_noise(p * 0.22 + 3.0)) * grit_scale;
	float sealed = step(0.55, r_noise(p * 0.12 + 40.0));
	float wobble = (r_noise(p * 9.0) - 0.5) * 0.012;
	float crack = ink_line(field + wobble, 0.012, aa * 0.25) * crack_zone * (1.0 - sealed) * mid;
	float snake = ink_line(field + wobble * 0.5, 0.028, aa * 0.25) * crack_zone * sealed * far_f;
	float yc = floor(p.y / 7.0);
	float ty0 = yc * 7.0 + 1.0 + 5.0 * r_hash(vec2(yc, 2.0));
	float across = abs(p.y - ty0 - (r_noise(vec2(p.x * 1.3, yc)) - 0.5) * 0.5);
	float span = step(abs(p.x - (r_hash(vec2(yc, 5.0)) - 0.5) * 6.0), 0.8 + 2.0 * r_hash(vec2(yc, 6.0)));
	float lateral = step(0.45, r_hash(vec2(yc, 4.0))) * span * grit_scale;
	float tar_across = step(0.5, r_hash(vec2(yc, 3.0)));
	crack = max(crack, ink_line(across, 0.012, aa) * lateral * (1.0 - tar_across) * mid);
	snake = max(snake, ink_line(across, 0.03, aa) * lateral * tar_across * far_f);
	float gator = track * smoothstep(0.6, 0.7, r_noise(p * vec2(0.6, 0.25) + 70.0)) * grit_scale;
	if (gator * mid > 0.01) {
		float edge = cell_edges(p * vec2(4.0, 3.0));
		crack = max(crack, ink_line(edge, 0.05, aa * 4.0) * gator * mid);
	}
	col = mix(col, base * 0.22, crack * 0.9);
	col = mix(col, vec3(0.03, 0.03, 0.035), snake * 0.95);
	gloss += snake;

	// Kerbside dust/sand, grime, litter adapted to dynamic road_half_width
	float dust = smoothstep(hw - 1.8, hw - 0.35, ax) * smoothstep(0.35, 0.65, r_noise(p * vec2(1.5, 0.4) + 31.0));
	vec3 dust_col = road_style == 1 ? vec3(0.62, 0.55, 0.40) : vec3(0.36, 0.33, 0.27);
	col = mix(col, dust_col, dust * (road_style == 1 ? 0.58 : (road_style == 2 ? 0.16 : 0.4)));
	float grime = smoothstep(hw - 1.3, hw - 0.15, ax) * (0.55 + 0.45 * r_noise(p * vec2(3.0, 0.5) + 2.0)) * grit_scale;
	col *= 1.0 - 0.38 * grime;
	col *= 1.0 - 0.2 * grime * road_dots(frag, grime * mid);
	if (road_style == 0) {
		vec2 li = floor(p * 4.0);
		float litter = step(0.985, r_hash(li + 50.0)) * smoothstep(hw - 2.2, hw - 0.8, ax) * fine;
		vec3 scrap = r_hash(li + 51.0) > 0.5 ? vec3(0.85, 0.82, 0.74) : vec3(0.72, 0.18, 0.2);
		col = mix(col, scrap, litter * step(length(fract(p * 4.0) - 0.5), 0.22));
	}

	// Potholes (Barangay mainly, rare on Coastal, none on sleek Makati)
	if (road_style != 2) {
		vec2 hs = vec2(3.5, 11.0);
		vec2 hc = floor(p / hs);
		vec2 hl = p - hc * hs;
		float hole = step(road_style == 1 ? 0.92 : 0.8, r_hash(hc + 61.0));
		vec2 hcen = hs * 0.5 + (r_hash2(hc + 62.0) - 0.5) * vec2(2.0, 7.0);
		float hrad = 0.22 + 0.3 * r_hash(hc + 63.0);
		vec2 hv = hl - hcen;
		float hd = length(hv * vec2(1.0, 0.8)) - hrad * (0.75 + 0.5 * r_noise(hl * 4.5 + hc));
		float inside = hole * step(hd, 0.0);
		float wall = smoothstep(-0.2, 0.9, hv.y / hrad);
		vec3 cavity = mix(base * 0.18, base * 0.62, wall);
		cavity *= 1.0 + 0.3 * stone * fine;
		col = mix(col, cavity, inside);
		float lip = hole * step(0.0, hd) * (1.0 - smoothstep(0.04, 0.14, hd)) * step(0.4, r_noise(hl * 14.0));
		col = mix(col, base * 1.35, lip * mid);
		col = mix(col, vec3(0.03), hole * ink_line(abs(hd), 0.022, aa) * far_f);
	}

	// Oil stains
	float lane = 1.0 - smoothstep(0.15, 0.6, abs(ax - hw * 0.5));
	float oil_n = r_noise(p * vec2(2.4, 0.8) + 9.0) + (r_noise(p * 6.0) - 0.5) * 0.12;
	float oil_zone = lane * step(0.0, oil_n - 0.7) * grit_scale;
	float oil_core = lane * step(0.0, oil_n - 0.78) * grit_scale;
	col = mix(col, col * vec3(0.74, 0.72, 0.7), oil_zone * 0.8);
	col = mix(col, base * vec3(0.38, 0.36, 0.35), oil_core);
	gloss += oil_zone * 0.7;

	// Manhole covers (urban roads only)
	if (road_style != 1) {
		float mc = floor(p.y / 30.0);
		float has_cover = step(road_style == 2 ? 0.65 : 0.45, r_hash(vec2(mc, 81.0)));
		vec2 mcen = vec2((r_hash(vec2(mc, 82.0)) > 0.5 ? 1.0 : -1.0) * (1.0 + 1.8 * r_hash(vec2(mc, 83.0))),
		                 mc * 30.0 + 6.0 + 18.0 * r_hash(vec2(mc, 84.0)));
		vec2 mv = p - mcen;
		float collar = box_dist(p, mcen, vec2(0.46));
		col = mix(col, vec3(0.3, 0.29, 0.27) * (0.9 + 0.2 * r_noise(p * 8.0)), has_cover * step(collar, 0.0));
		col = mix(col, base * 0.3, has_cover * ink_line(abs(collar), 0.025, aa) * far_f);
		float mr = length(mv);
		float lid = has_cover * step(mr, 0.33);
		float studs = step(0.55, fract(mv.x * 11.0)) * step(0.55, fract(mv.y * 11.0));
		float rings_on = ink_line(abs(mr - 0.2), 0.015, aa) * fine;
		vec3 iron = vec3(0.17, 0.16, 0.155) * (1.0 + 0.55 * studs * fine) + vec3(0.06, 0.025, 0.0) * smoothstep(0.55, 0.8, r_noise(mv * 9.0));
		iron = mix(iron, vec3(0.05), rings_on);
		col = mix(col, iron, lid);
		col = mix(col, vec3(0.02), has_cover * ink_line(abs(mr - 0.33), 0.022, aa) * far_f);
		gloss += lid * 0.8;
	}

	// Drain grates near curb
	if (road_style != 1) {
		float gc = floor(p.y / 18.0);
		float has_grate = step(0.3, r_hash(vec2(gc, side * 91.0)));
		vec2 gcen = vec2(side * (hw - 0.55), gc * 18.0 + 3.0 + 12.0 * r_hash(vec2(gc, side * 92.0)));
		float gd = box_dist(p, gcen, vec2(0.2, 0.48));
		float stain = has_grate * (1.0 - smoothstep(0.0, 0.6, gd)) * (0.6 + 0.4 * r_noise(p * 6.0)) * grit_scale;
		col *= 1.0 - 0.35 * stain;
		vec2 gv = p - gcen;
		float slot = step(0.45, fract(gv.y * 9.0 + 0.5)) * step(box_dist(p, gcen, vec2(0.15, 0.43)), 0.0);
		vec3 grate = mix(vec3(0.24, 0.23, 0.22), vec3(0.015), slot * (0.3 + 0.7 * mid));
		col = mix(col, grate, has_grate * step(gd, 0.0));
		col = mix(col, vec3(0.02), has_grate * ink_line(abs(gd), 0.02, aa) * far_f);
		gloss += has_grate * step(gd, 0.0) * (1.0 - slot) * 0.6;
	}

	// Lane markings and zebra crossings (location-aware!)
	float wear = road_style == 2 ? 0.95 : (smoothstep(0.3, 0.75, r_noise(p * vec2(4.0, 0.8) + 21.0)) * (1.0 - 0.6 * track));
	if (road_style != 2) {
		wear *= 1.0 - fine * step(0.72, r_noise(p * 18.0));
	}
	if (road_style == 2) {
		// Makati / BGC 4-lane avenue: double solid yellow center median + crisp dashed white lane lines + white edge lines
		float dbl_y = max(1.0 - smoothstep(0.07, 0.07 + aa, abs(ax - 0.16)), 0.0);
		float lane_dash = step(fract(p.y / 6.5), 0.48) * (1.0 - smoothstep(0.08, 0.08 + aa, abs(ax - hw * 0.5)));
		float edge_w = 1.0 - smoothstep(0.09, 0.09 + aa, abs(ax - (hw - 0.35)));
		col = mix(col, vec3(0.98, 0.80, 0.22), dbl_y * 0.94);
		col = mix(col, vec3(0.94, 0.95, 0.96), max(lane_dash, edge_w) * 0.92);
	} else if (road_style == 1) {
		// El Nido / La Union scenic highway: dashed yellow center + crisp white coastal shoulder lines
		float dash = step(fract(p.y / 6.5), 0.45) * (1.0 - smoothstep(0.09, 0.09 + aa, ax));
		float shoulder = 1.0 - smoothstep(0.09, 0.09 + aa, abs(ax - (hw - 0.42)));
		col = mix(col, vec3(0.95, 0.84, 0.36), dash * wear * 0.9);
		col = mix(col, vec3(0.92, 0.92, 0.88), shoulder * 0.85);
	} else {
		// Classic Barangay street
		float dash = step(fract(p.y / 6.0), 0.5) * (1.0 - smoothstep(0.1, 0.1 + aa, ax));
		float zc = floor(p.y / 120.0);
		float zebra_on = step(0.45, r_hash(vec2(zc, 101.0)));
		float zy = zc * 120.0 + 40.0 + 50.0 * r_hash(vec2(zc, 102.0));
		float zebra = zebra_on * step(abs(p.y - zy), 1.6) * step(0.5, fract(p.x / 1.1 + 0.25)) * step(ax, hw - 1.0);
		float stop_line = zebra_on * step(abs(p.y - zy + 2.6), 0.18) * step(ax, hw - 1.0) * step(p.x, 0.0);
		float zebra_wear = smoothstep(0.2, 0.6, r_noise(p * vec2(2.5, 3.0) + 55.0)) * (1.0 - 0.7 * track);
		col = mix(col, vec3(0.92, 0.84, 0.52), dash * wear * 0.9);
		col = mix(col, vec3(0.88, 0.88, 0.84), max(zebra, stop_line) * zebra_wear * 0.85);
		col = mix(col, base * 0.22, crack * 0.9 * max(dash, zebra));
	}
	gloss += night_glow * 0.22;

	return vec4(col, clamp(gloss, 0.0, 1.0));
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float eye_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 base_c = srgb_to_lin(tint.rgb);
	vec4 surf = road_albedo(UV, base_c, eye_dist, FRAGCOORD.xy);
	ALBEDO = lin_to_srgb(surf.rgb);
	EMISSION = lin_to_srgb(surf.rgb * vec3(0.24, 0.22, 0.18) * night_glow);
#else
	vec4 surf = road_albedo(UV, tint.rgb, eye_dist, FRAGCOORD.xy);
	ALBEDO = surf.rgb;
	EMISSION = surf.rgb * vec3(0.24, 0.22, 0.18) * night_glow;
#endif
	ROUGHNESS = 1.0 - surf.a;
	METALLIC = 0.0;
}

void light() {
	float lit = max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION;
	float sun_band = 0.62 * smoothstep(0.045, 0.115, lit) + 0.38 * smoothstep(0.385, 0.455, lit);
	vec3 fill_view = normalize((VIEW_MATRIX * vec4(normalize(fill_dir), 0.0)).xyz);
	float fill_band = 0.62 * smoothstep(0.045, 0.115, max(dot(NORMAL, fill_view), 0.0));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 amb_c = srgb_to_lin(ambient_color);
	vec3 fill_c = srgb_to_lin(fill_color);
#else
	vec3 amb_c = ambient_color;
	vec3 fill_c = fill_color;
#endif
	vec3 total_light = amb_c + LIGHT_COLOR * sun_band + (fill_c * fill_power) * fill_band;
	vec3 shade_tint = mix(vec3(0.90, 0.92, 1.20), vec3(1.0), sun_band);
	vec3 rgb = ALBEDO * total_light * shade_tint;
	float spec = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 60.0);
	float gloss = 1.0 - ROUGHNESS;
	rgb += LIGHT_COLOR * step(0.45, spec) * step(0.5, sun_band) * gloss * 0.35;
	float shade = 1.0 - sun_band;
	vec2 cell_dots = FRAGCOORD.xy / 5.0;
	float dots = step(length(fract(vec2(cell_dots.x - cell_dots.y, cell_dots.x + cell_dots.y) * 0.7071) - 0.5), 0.38 * shade);
	rgb *= 1.0 - 0.28 * dots * shade;
	DIFFUSE_LIGHT = rgb;
	SPECULAR_LIGHT = vec3(0.0);
}
