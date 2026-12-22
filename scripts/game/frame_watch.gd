class_name FrameWatch
extends RefCounted
## Notices a computer that draws the game too slowly, for players who never
## open the settings. GameRoot calls frame() once a frame; it answers true when
## the picture stayed slow for LOOKS looks in a row, then starts over.

const WARM := 8.0                      # seconds after a load: the driver is still building its shaders
const LOOK := 5.0                      # seconds counted at a time
const LOOKS := 2
const SLOW := 36.0                     # frames a second; below this walking feels heavy

var refresh := 60.0                    # what the screen shows at most (vsync keeps to it)
var _from := -1.0                      # when the running look began; negative: begin at the next frame
var _frames := 0
var _slow := 0


## The room changed, the window was away: what was counted says nothing.
func restart() -> void:
	_from = -1.0
	_frames = 0
	_slow = 0


## `now` in seconds. The clock is read, not the frame's delta: the engine cuts
## that off when frames get very long.
func frame(now: float) -> bool:
	if _from < 0.0:
		_from = now + WARM
	if now < _from:
		return false
	_frames += 1
	if now - _from < LOOK:
		return false
	var fps := (_frames - 1) / (now - _from)
	_from = now
	_frames = 1
	_slow = _slow + 1 if fps < minf(SLOW, refresh * 0.7) else 0
	if _slow < LOOKS:
		return false
	restart()
	return true
