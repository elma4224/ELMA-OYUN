class_name SoftBox
extends StyleBox
## A rounded card: a soft shadow under it, an orange rim that melts into a
## clean face. Laid from plain rounded boxes, so it is sharp at every size.

var _layers: Array[StyleBoxFlat] = []
var _insets: Array[float] = []
var _reach := 0.0                       # how far the shadow goes past the box
var shift := Vector2.ZERO


static func _pad(b: StyleBox, pad: Vector2) -> void:
	b.content_margin_left = pad.x
	b.content_margin_right = pad.x
	b.content_margin_top = pad.y
	b.content_margin_bottom = pad.y


## A plain rounded box: a face and, when `width` is given, a line round it.
static func flat(face: Color, radius: float, pad := Vector2.ZERO, line := Color.TRANSPARENT, width := 0.0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = face
	b.set_corner_radius_all(roundi(radius))
	b.corner_detail = 10
	if width > 0.0:
		b.border_color = line
		b.set_border_width_all(maxi(1, roundi(width)))
	_pad(b, pad)
	return b


## The card. `rim` is the colour of its edge, `width` how thick that is, `melt`
## how far it fades into the face, `lift` how high the card lies over the ground.
static func card(face: Color, radius: float, pad: Vector2, rim: Color, width: float, melt := 0.0, lift := 0.0) -> SoftBox:
	var c := SoftBox.new()
	_pad(c, pad)
	if width > 0.0 or lift > 0.0:
		var edge := flat(rim, radius)
		if lift > 0.0:
			edge.shadow_color = Color(0.10, 0.07, 0.06, 0.34)
			edge.shadow_size = roundi(lift)
			edge.shadow_offset = Vector2(0, lift * 0.30)
			c._reach = lift * 1.4
		c._layers.append(edge)
		c._insets.append(0.0)
	var body := flat(face, maxf(1.0, radius - width))
	if melt > 0.0:
		body.border_color = face.lerp(rim, 0.42)
		body.set_border_width_all(roundi(melt))
		body.border_blend = true
	c._layers.append(body)
	c._insets.append(width)
	return c


func _draw(item: RID, rect: Rect2) -> void:
	for i in _layers.size():
		_layers[i].draw(item, Rect2(rect.position + shift, rect.size).grow(-_insets[i]))


func _get_draw_rect(rect: Rect2) -> Rect2:
	return Rect2(rect.position + shift, rect.size).grow(_reach)
