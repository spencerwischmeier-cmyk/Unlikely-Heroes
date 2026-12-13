extends RefCounted
## phone342: phone/web build guard after the 12-12/12-13 layers (`--no-phone342` turns its fixes off).
##  - focus329's "the click that takes the mouse back only grabs it" rule also caught the click a phone browser
##    makes up for every new first finger (emulated from the touch): with FIRE held, putting the thumb back on the
##    stick released FIRE. Clicks emulated from touch are not mouse clicks: the rule now leaves them alone.
static var ON := not OS.get_cmdline_user_args().has("--no-phone342")

## true for a mouse click that a touch screen made up (focus329's click rule skips it)
static func touch_click(e: InputEvent) -> bool:
	return ON and e.device == InputEvent.DEVICE_ID_EMULATION
