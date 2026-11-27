shader_type sky;

// Faithful port of Jeepney Jam's sky_core.glsl.
uniform vec3 zenith_color : source_color = vec3(0.247, 0.561, 0.847);
uniform vec3 horizon_color : source_color = vec3(0.749, 0.894, 0.949);
uniform vec3 sun_dir = vec3(-0.45, 0.82, 0.36);
uniform vec3 sun_radiance : source_color = vec3(1.0, 0.945, 0.839);
uniform vec3 moon_dir = vec3(0.42, 0.58, 0.70);
uniform float cloud_time = 0.0;
uniform float noon_glare = 0.0;
uniform float night_amount = 0.0;

float sky_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float sky_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(sky_hash(i), sky_hash(i + vec2(1.0, 0.0)), u.x),
	           mix(sky_hash(i + vec2(0.0, 1.0)), sky_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float sky_puffs(vec2 p) {
	float total = 0.0;
	float amplitude = 0.55;
	for (int i = 0; i < 4; i++) {
		total += amplitude * sky_noise(p);
		p = vec2(p.x * 1.6 - p.y * 1.2, p.x * 1.2 + p.y * 1.6) + vec2(3.1, 7.7);
		amplitude *= 0.47;
	}
	return total;
}

float sky_dots(vec2 frag, float amount, float size) {
	vec2 cell = frag / size;
	vec2 r = vec2(cell.x - cell.y, cell.x + cell.y) * 0.7071;
	return step(length(fract(r) - 0.5), 0.62 * sqrt(clamp(amount, 0.0, 1.0)));
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 sdir = normalize(sun_dir);
	float up = clamp(dir.y, 0.0, 1.0);
	vec3 sun_tint = sun_radiance / max(max(sun_radiance.r, sun_radiance.g), max(sun_radiance.b, 0.001));
	vec2 frag = SCREEN_UV * vec2(1280.0, 800.0);

	// Posterized gradient
	float g = smoothstep(0.0, 0.9, pow(up, 0.65));
	g = mix(g, floor(g * 6.0 + 0.5) / 6.0, 0.45);
	vec3 col = mix(horizon_color, zenith_color, g);

	// Rooftop smog band
	float smog = smoothstep(0.0, 0.035, up) * smoothstep(0.2, 0.05, up);
	col = mix(col, horizon_color * vec3(0.9, 0.84, 0.76), smog * 0.45);

	// Halftone print screen deepening toward zenith
	col = mix(col, zenith_color * 0.8, sky_dots(frag, smoothstep(0.35, 1.0, g) * 0.45, 7.0) * 0.4);

	// Sun glow, comic ray burst, and inked disc (fades cleanly below horizon)
	float sun_vis = smoothstep(-0.08, 0.08, sdir.y) * (1.0 - night_amount * 0.95);
	float sd = dot(dir, sdir);
	float glow = smoothstep(0.7, 1.0, sd) * sun_vis;
	col = mix(col, mix(col, sun_tint, 0.55) + vec3(0.08), glow * glow * 0.75);
	vec3 side = cross(sdir, vec3(0.0, 1.0, 0.0));
	side = side / max(length(side), 0.0001);
	vec3 lift = cross(side, sdir);
	float a = dot(dir, side);
	float b = dot(dir, lift);
	float pseudo = a / (abs(a) + abs(b) + 0.00001);
	float angle = b >= 0.0 ? 1.0 - pseudo : 3.0 + pseudo;
	float ray = step(0.5, fract(angle * 5.0 + cloud_time * 0.004));
	col = mix(col, col + sun_tint * 0.14, ray * smoothstep(0.82, 0.985, sd) * smoothstep(0.9985, 0.993, sd) * sun_vis);
	vec3 disc = mix(vec3(1.0, 0.98, 0.85), sun_tint, 0.25);
	col = mix(col, vec3(0.07, 0.05, 0.09), smoothstep(0.9955, 0.9962, sd) * (1.0 - noon_glare) * sun_vis);
	col = mix(col, disc, smoothstep(0.9969, 0.9974, sd) * sun_vis);

	// Twinkling comic stars and glowing moon at dusk/night
	if (night_amount > 0.02 && up > 0.03) {
		vec3 mdir = normalize(moon_dir);
		float md = dot(dir, mdir);
		float moon_vis = smoothstep(-0.05, 0.12, mdir.y) * night_amount;
		float m_halo = smoothstep(0.90, 1.0, md) * moon_vis;
		col += vec3(0.28, 0.36, 0.55) * m_halo * m_halo * 0.7;
		col = mix(col, vec3(0.96, 0.97, 1.0) * 1.25, smoothstep(0.9978, 0.9983, md) * moon_vis);

		vec2 star_uv = dir.xz / (up + 0.22) * 34.0;
		vec2 si = floor(star_uv);
		vec2 sf = fract(star_uv) - 0.5;
		float sh = sky_hash(si);
		if (sh > 0.925) {
			float twinkle = 0.65 + 0.35 * sin(cloud_time * 2.5 + sh * 80.0);
			float sr = 0.12 + 0.12 * fract(sh * 31.7);
			float star = (1.0 - smoothstep(sr * 0.5, sr, length(sf))) * twinkle;
			vec3 scol = mix(vec3(0.85, 0.92, 1.0), vec3(1.0, 0.94, 0.78), fract(sh * 13.3));
			col += scol * star * night_amount * smoothstep(0.06, 0.35, up) * 1.1;
		}
	}

	// Drifting cel-shaded clouds
	float mask = smoothstep(0.005, 0.12, up);
	float lifted = up + 0.08;
	vec2 radial = dir.xz / max(length(dir.xz), 0.001);
	vec2 uv = dir.xz / lifted * 1.5 + vec2(cloud_time * 0.03, cloud_time * 0.012);
	float bank = smoothstep(0.3, 0.65, sky_noise(uv * 0.3 + vec2(11.0, 3.0)));
	float threshold = 0.56 - 0.04 * mask + 0.12 * (1.0 - bank);
	float c = sky_puffs(uv);
	if (mask > 0.0 && c > threshold - 0.02) {
		float above = sky_puffs(uv - radial * 0.3);
		float dens = c - threshold;
		float light = 0.6 + (c - above) * 5.0 + dens * 3.0;
		vec3 day_lit = mix(vec3(1.0, 1.0, 0.98), sun_tint, 0.22);
		vec3 night_lit = mix(zenith_color * 1.8, vec3(0.22, 0.26, 0.42), 0.5);
		vec3 lit = mix(day_lit, night_lit, night_amount);
		vec3 shade = mix(lit, mix(zenith_color, vec3(0.35, 0.38, 0.58), 0.4), 0.55);
		vec3 mid = mix(lit, shade, 0.4);
		vec3 body = light > 0.62 ? lit : (light > 0.34 ? mid : shade);
		float under = clamp((0.5 - light) * 2.2, 0.0, 1.0);
		body = mix(body, shade * 0.8, sky_dots(frag, under, 5.0) * 0.6);
		float ink_width = 0.012 + 0.018 * mask;
		float cover = smoothstep(-0.004, 0.004, dens);
		float ink = 1.0 - smoothstep(ink_width, ink_width + 0.006, dens);
		body = mix(body, vec3(0.06, 0.05, 0.11), ink * 0.9);
		col = mix(col, body, cover * mask * (1.0 - night_amount * 0.35));
	}
	float streak = sky_noise(vec2(uv.x * 0.35 + uv.y * 0.2, uv.y * 3.5 - uv.x * 0.6) + 40.0);
	col = mix(col, mix(col, vec3(1.0), 0.35 * (1.0 - night_amount * 0.7)), step(0.78, streak) * mask * step(c, threshold - 0.02) * 0.8);
	COLOR = col;
}
