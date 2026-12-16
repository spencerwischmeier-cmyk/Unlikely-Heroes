extends RefCounted
## warn419 (2026-12-15): a clean output log. Every engine / script WARNING and ERROR in the test battery (story-auto PC and
## phone, --traverse=all, an --enemy-test=zone fight, the reload410 census, --react-test) and in a windowed
## gl_compatibility run was traced to its cause and fixed at the source. `--no-warn419` turns the fixes off.
## No gameplay or look change: what is skipped on gl_compatibility (fog volumes, Forward+-only environment effects)
## draws nothing there anyway. The list of fixes is at each call site, tagged "warn419".
static var ON: bool = not OS.get_cmdline_user_args().has("--no-warn419")

## gl_compatibility (the web / phone build, and the xvfb stills): no FogVolume shaders, no SSIL/SSR/volumetric fog. SDFGI and
## TAA stay requested there (refl378 probes and pc126/set260 MSAA key off those flags, so they are part of the look).
static func compat() -> bool:
	return ON and RenderingServer.get_current_rendering_method() == "gl_compatibility"
