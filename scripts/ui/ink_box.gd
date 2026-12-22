class_name InkBox
extends StyleBox
## A nine-patch box whose picture is shown at half its size, so paper edges and
## ink lines stay sharp on large screens. `margin` is the fixed corner and
## `spill` the part of the picture outside the box (its shadow), both in
## picture pixels.

@export var texture: Texture2D
@export var margin := 24.0
@export var spill := 0.0
@export var tint := Color.WHITE
@export var shift := Vector2.ZERO


static func make(p_texture: Texture2D, p_margin: float, p_spill := 0.0, p_tint := Color.WHITE, pad := Vector2(14, 8)) -> InkBox:
	var b := InkBox.new()
	b.texture = p_texture
	b.margin = p_margin
	b.spill = p_spill
	b.tint = p_tint
	b.content_margin_left = pad.x
	b.content_margin_right = pad.x
	b.content_margin_top = pad.y
	b.content_margin_bottom = pad.y
	return b


func _draw(item: RID, rect: Rect2) -> void:
	if texture == null:
		return
	var r := rect.grow(spill * 0.5)
	r.position += shift
	var m := Vector2.ONE * (margin + spill)
	RenderingServer.canvas_item_add_set_transform(item, Transform2D(Vector2(0.5, 0), Vector2(0, 0.5), r.position))
	RenderingServer.canvas_item_add_nine_patch(item, Rect2(Vector2.ZERO, r.size * 2.0), Rect2(Vector2.ZERO, texture.get_size()),
		texture.get_rid(), m, m, RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, true, tint)
	RenderingServer.canvas_item_add_set_transform(item, Transform2D.IDENTITY)


func _get_draw_rect(rect: Rect2) -> Rect2:
	var r := rect.grow(spill * 0.5)
	r.position += shift
	return r
