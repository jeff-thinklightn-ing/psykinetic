class_name UiMapMark
extends Button
## A map mark on a row (854 amended (15); TASK 104's buttons104 mock, "Carry word to Maud the farmer"): the theme's
## MapMark type. It is a round chip (the price chip's ink and rim) holding the world map's place dot, ringed in brass.
## It is its own press target, no smaller than a window's close (the type's size). Under the pointer or pressed, the
## chip's rim and the ring light brass_bright, and the row it sits in does not. The caller connects pressed (the
## world map on the place) and sets the tip's words.


func _init() -> void:
	theme_type_variation = &"MapMark"
	focus_mode = Control.FOCUS_NONE
	size_flags_horizontal = Control.SIZE_SHRINK_END
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_ENTER_TREE:
		var side := float(get_theme_constant(&"size", &"MapMark"))
		custom_minimum_size = Vector2(side, side)


## Whether it shows lit (under the pointer or pressed).
func lit() -> bool:
	return is_pressed() or is_hovered() or get_draw_mode() == DRAW_PRESSED


func _draw() -> void:
	var middle := size / 2.0
	var ring := float(get_theme_constant(&"ring", &"MapMark")) / 2.0
	var dot := float(get_theme_constant(&"dot", &"MapMark")) / 2.0
	var stroke := float(get_theme_constant(&"ring_width", &"MapMark"))
	draw_arc(middle, ring, 0.0, TAU, 32, get_theme_color(&"ring_lit" if lit() else &"ring", &"MapMark"), stroke, true)
	draw_circle(middle, dot, get_theme_color(&"dot", &"MapMark"))
	draw_arc(middle, dot, 0.0, TAU, 24, get_theme_color(&"dot_rim", &"MapMark"),
		float(get_theme_constant(&"dot_rim_width", &"MapMark")), true)
