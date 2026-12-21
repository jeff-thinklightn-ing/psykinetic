class_name UiBar
extends Control
## A share as a bar (854 amended (15); the parts' design, C:/dev/review/ui-design/parts_design.md: UiBar; TASK 104's
## buttons104 mock, the fund line under "Give toward the town's field"): the theme's Bar type. The track is a
## dark pill with a faint rim; [member value] fills it in brass from the left; [member more], what a press would add,
## follows the fill in brass_bright, a split in the outline colour between them, so the lit share reads at 720.
## Its size is the type's width and height constants: it does not stretch to its row. Not for health or stamina
## on the HUD (Jeff's no-bars rule).

## The share filled, 0 to 1.
var value := 0.0:
	set(share):
		value = clampf(share, 0.0, 1.0)
		queue_redraw()
## What a press would add after the fill, 0 to 1 (capped at what is left).
var more := 0.0:
	set(share):
		more = clampf(share, 0.0, 1.0)
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_ENTER_TREE:
		custom_minimum_size = Vector2(get_theme_constant(&"width", &"Bar"), get_theme_constant(&"height", &"Bar"))


## The press's share as drawn: [member more], no further than the bar's end.
func shown_more() -> float:
	return minf(more, 1.0 - value)


func _draw() -> void:
	var whole := Rect2(Vector2.ZERO, size)
	draw_style_box(get_theme_stylebox(&"track", &"Bar"), whole)
	var tall := size.y
	var filled := size.x * value
	var lit := size.x * shown_more()
	if lit > 0.0:
		# Drawn from the start under the fill, so its round left end is hidden and only the share after the fill shows.
		draw_style_box(get_theme_stylebox(&"more", &"Bar"), Rect2(Vector2.ZERO, Vector2(maxf(tall, filled + lit), tall)))
	if value > 0.0:
		draw_style_box(get_theme_stylebox(&"fill", &"Bar"), Rect2(Vector2.ZERO, Vector2(maxf(tall, filled), tall)))
	if lit > 0.0 and value > 0.0:
		var split := float(get_theme_constant(&"split", &"Bar"))
		var x := maxf(tall, filled)
		draw_rect(Rect2(x - split / 2.0, split / 2.0, split, tall - split), get_theme_color(&"split", &"Bar"))
