extends RefCounted
## far542 (level 1, PC): the floating islands painted on the far horizon rings (shaders/skyline_far.gdshader) were
## stretched to four or five times their height, so they showed as flat see-through slabs with ruler-straight tops, and
## the houses on them hung a little above the deck as loose squares. Same number of islands at the same places and
## heights, in the same haze: they now have an island's outline (a low hill, a craggy tapering rock below) and their
## houses, domes and spires stand on it. Only the text of the PC rings' shader changes. `--no-far542` = as before.

const Device := preload("res://scripts/device.gd")
const G1153 := preload("res://scripts/level/g1153/g1153.gd")      # light and shade on the islands
const FROM := "		float cx = 0.25 + 0.5 * h1(ii + 5.0);"
const UNTIL := "	// ---- drifting airships"
const ISLANDS := """		// far542: X and Y in ring radii, so that nothing is stretched
		float cx = 0.25 + 0.5 * h1(ii + 5.0);
		float span = top_ev - horizon_y;
		float W = 0.04 + 0.06 * h1(ii + 13.0);                         // half-width
		float X = (ifr - cx) / isl_cols * 6.2831 / W;                   // -1 .. 1 across the island
		float Y = (y - 0.22 - 0.4 * h1(ii + 9.0)) * span / W;           // 0 at the deck
		if (abs(X) < 1.3 && Y > -1.6 && Y < 1.0) {
			float px = clamp(fwidth(ev) / W, 0.002, 0.2) + 0.012 * soft;
			float s1 = h1(ii + 21.0) * 40.0;
			float hill = 0.07 * (1.0 - X * X) * (0.6 + 0.8 * vn(X * 3.0 + s1));
			// the rock: widest at the deck, stepping in to one or two craggy tips
			float tipx = (h1(ii + 17.0) - 0.5) * 0.7;
			float d1 = 1.0 - pow(clamp(abs(X - tipx * (1.0 - abs(X))), 0.0, 1.0), 0.8);
			float crag = 0.62 * vn(X * 4.0 + s1) + 0.38 * vn(X * 11.0 + s1 * 1.7);
			float under = (0.06 + 0.95 * d1 * (0.45 + 0.75 * crag)) * (0.75 + 0.4 * h1(ii + 25.0));
			under *= smoothstep(1.0, 0.93, abs(X));
			float land = smoothstep(-px, px, hill - Y) * smoothstep(-px, px, Y + under) * smoothstep(-px, px, 1.0 - abs(X));
			// houses, domes and spires on the deck, standing in the ground
			float hu = X * 4.5; float hid = floor(hu); float hx = fract(hu) - 0.5;
			float hr = h1(ii * 5.0 + hid);
			float hh = hill + (0.07 + 0.3 * hr * hr) * (1.15 - abs(X));
			float hw = 0.24 + 0.22 * h1(ii * 3.0 + hid + 4.0);
			float roof = h1(ii * 7.0 + hid) > 0.5 ? 0.1 * sqrt(max(1.0 - hx * hx / (hw * hw), 0.0)) : 0.0;
			float there = step(0.3, h1(ii * 2.0 + hid)) * step(abs(hid + 0.5), 3.4);
			float house = smoothstep(-px, px, hh + roof - Y) * smoothstep(-px * 4.5, px * 4.5, hw - abs(hx));
			float mast = smoothstep(-px, px, hh + 0.22 - Y) * smoothstep(-px * 4.5, px * 4.5, 0.035 - abs(hx)) * step(0.86, hr);
			house = max(house, mast) * there * step(0.0, Y);
			float inside = max(land, house);
			a = max(a, inside);
			// the sun's side of the houses and the deck's edge catch the light
			lit = max(lit, max(house * step(hx, -hw * 0.35), land * smoothstep(-0.05, 0.02, Y - hill + 0.05) * 0.6));
			if (lights > 0.0 && lite < 0.5) glow = max(glow, house * step(0.86, h2(vec2(floor(Y * 26.0), floor(hu * 7.0)))) * lights * 0.5);
		}
	}

"""
const VN := "void vertex() { }"
const VN_TO := "float vn(float x) { float i = floor(x); float f = fract(x); return mix(h1(i), h1(i + 1.0), f * f * (3.0 - 2.0 * f)); }\n\nvoid vertex() { }"

static var _sh: Shader

static func shader(base: Shader) -> Shader:
	if Device.tier() != "pc" or OS.get_cmdline_user_args().has("--no-far542"): return base
	if _sh == null:
		var code := base.code
		var i := code.find(FROM); var j := code.find(UNTIL)
		if i < 0 or j < i or not code.contains(VN):
			print("[far542] the far skyline's shader has changed, islands left as they were")
			return base
		_sh = Shader.new(); _sh.code = G1153.island((code.left(i) + ISLANDS + code.substr(j)).replace(VN, VN_TO))
	return _sh
