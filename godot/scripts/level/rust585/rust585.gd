extends RefCounted
## rust585 (`--no-rust585` = off; PC only): rust on the shipping containers up close (sharp182/container_crisp.gdshader, every
## container in the level). The patches were cut from one smooth noise, so they had round, even outlines like blobs of brown paint.
## The same patches, in the same places and amount, have ragged flaking edges now, a chipped rim of bare primer, darker and
## more orange spots inside, small pits round them and stains running down below. Fine detail fades out before it gets thinner
## than a pixel. The rust's colour is the brown it always was on the web version; the PC renderer drew it far too pale (srgb528). The shader's text is changed once, in place, before a container uses it, so later passes still know its file.
const Device := preload("res://scripts/device.gd")
const FROM := "	// rust: crisp-edged patches, heavier on the frame and the lower panels\n"
const TO := "	// paint grain up close\n"
const NEW := """	// rust585: the same patches with ragged edges, chipped rim, mottled inside and stains below
	vec2 rp = vec2(u, v); float rpx = max(length(fwidth(lp)), 0.0005);
	float k1 = 1.0 - smoothstep(0.010, 0.030, rpx); float k2 = 1.0 - smoothstep(0.004, 0.012, rpx);
	vec2 so = vec2(seed * 7.0, seed * 3.0 + float(face));
	vec2 rw = rp + (vec2(vnoise(rp * 8.0 + so), vnoise(rp * 8.0 + so + 19.0)) - 0.5) * 0.045;
	float n = fbm(vec2(rw.x * 2.8, rw.y * 1.1) + seed * 13.0 + float(face) * 5.3);
	float n2 = vnoise(rw * 14.0 + seed * 7.0);
	float f1 = mix(0.5, vnoise(rp * 37.0 + so), k1); float f2 = mix(0.5, vnoise(rp * 95.0 + so), k2);
	float bias = ((frame || corner) ? 0.14 : 0.0) + 0.1 * (1.0 - smoothstep(-hv, -hv + 0.7, v)) * (face != 1 ? 1.0 : 0.0);
	float rf = n * 0.8 + n2 * 0.17 + (f1 - 0.5) * 0.17 + (f2 - 0.5) * 0.11 + 0.04 + bias;
	float soft = 0.006 + 0.25 * rpx;
	float rust = smoothstep(0.762 - soft, 0.762 + soft, rf) * rust_amt;
	// pits: small spots near the patches
	rust = max(rust, smoothstep(0.80, 0.86, f1 * 0.75 + 0.25 * f2) * smoothstep(0.62, 0.72, n * 0.8 + n2 * 0.17 + 0.04 + bias) * k1 * 0.8 * rust_amt);
	float deep = smoothstep(0.77, 0.90, rf);
	vec3 rust_col = mix(vec3(0.50, 0.28, 0.14), vec3(0.27, 0.15, 0.095), deep * 0.75 + 0.25 * f1);
	rust_col = mix(rust_col, vec3(0.60, 0.35, 0.17), smoothstep(0.55, 0.85, vnoise(rp * 21.0 + 5.0 + so)) * 0.55 * (1.0 - deep));
	rust_col *= 0.84 + 0.32 * f2;
	// written as it looks on screen; the PC renderer wants linear light, and showed the old rust as pale peach
	rust_col = OUTPUT_IS_SRGB ? rust_col : pow(rust_col, vec3(2.2));
	// dull paint round a patch, and the lifted, chipped edge of the paint itself
	float halo = smoothstep(0.68, 0.75, rf) * (1.0 - rust);
	col *= 1.0 - 0.12 * halo;
	float rim = smoothstep(0.738 - rpx * 0.2, 0.752, rf) * (1.0 - rust) * k1;
	col = mix(col, col * 0.75 + vec3(0.16, 0.14, 0.12), rim * 0.55);
	// stains that ran down from the patch above
	if (face != 1) {
		float up = fbm(vec2(u * 2.8, (v + 0.26) * 1.1) + seed * 13.0 + float(face) * 5.3) * 0.8 + 0.135 + 0.1 * (1.0 - smoothstep(-hv, -hv + 0.7, v + 0.26));
		float run = smoothstep(0.68, 0.80, up) * smoothstep(0.38, 0.75, vnoise(vec2(u * 26.0 + seed * 40.0, v * 1.3))) * (1.0 - rust);
		col = mix(col, col * vec3(0.72, 0.56, 0.44), run * 0.65 * rust_amt);
	}
	col = mix(col, rust_col, rust);
	rough = mix(rough, 0.9, rust); metal = mix(metal, 0.1, rust);
"""
static var ON: bool = not OS.get_cmdline_user_args().has("--no-rust585")

static func patch(sh: Shader) -> Shader:
	if not ON or sh == null or Device.tier() != "pc" or Device.lite() or sh.code.contains("rust585"): return sh
	var a := sh.code.find(FROM); var b := sh.code.find(TO)
	if a > 0 and b > a: sh.code = sh.code.substr(0, a) + NEW + sh.code.substr(b)
	else: push_warning("[rust585] container_crisp.gdshader has changed, left as it is")
	return sh
