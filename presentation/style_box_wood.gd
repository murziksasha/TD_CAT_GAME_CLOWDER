extends StyleBox

# Painted 9-slice. source_margin is in texture pixels. The on-screen corner
# shrinks to fit short HUD bars, and it does not add to the control's minimum size.
@export var texture: Texture2D
@export var source_margin: int = 38
@export var max_corner: float = 22.0

func _get_minimum_size() -> Vector2:
	return Vector2.ZERO

func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if texture == null or rect.size.x < 2.0 or rect.size.y < 2.0:
		return
	var tex_size := texture.get_size()
	var margin := minf(float(source_margin), minf(tex_size.x, tex_size.y) * 0.45)
	if margin < 1.0:
		return
	var corner := minf(margin, minf(rect.size.x, rect.size.y) * 0.34)
	corner = minf(corner, max_corner)
	if corner < 1.0:
		return
	var x := rect.position.x
	var y := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	var sw := tex_size.x
	var sh := tex_size.y
	var dests: Array[Rect2] = [
		Rect2(x, y, corner, corner),
		Rect2(x + corner, y, w - corner * 2.0, corner),
		Rect2(x + w - corner, y, corner, corner),
		Rect2(x, y + corner, corner, h - corner * 2.0),
		Rect2(x + corner, y + corner, w - corner * 2.0, h - corner * 2.0),
		Rect2(x + w - corner, y + corner, corner, h - corner * 2.0),
		Rect2(x, y + h - corner, corner, corner),
		Rect2(x + corner, y + h - corner, w - corner * 2.0, corner),
		Rect2(x + w - corner, y + h - corner, corner, corner),
	]
	var srcs: Array[Rect2] = [
		Rect2(0, 0, margin, margin),
		Rect2(margin, 0, sw - margin * 2.0, margin),
		Rect2(sw - margin, 0, margin, margin),
		Rect2(0, margin, margin, sh - margin * 2.0),
		Rect2(margin, margin, sw - margin * 2.0, sh - margin * 2.0),
		Rect2(sw - margin, margin, margin, sh - margin * 2.0),
		Rect2(0, sh - margin, margin, margin),
		Rect2(margin, sh - margin, sw - margin * 2.0, margin),
		Rect2(sw - margin, sh - margin, margin, margin),
	]
	var tex_rid := texture.get_rid()
	for i in 9:
		var dest := dests[i]
		if dest.size.x < 0.5 or dest.size.y < 0.5:
			continue
		RenderingServer.canvas_item_add_texture_rect_region(to_canvas_item, dest, tex_rid, srcs[i])
