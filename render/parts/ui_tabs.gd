class_name UiTabs
extends HBoxContainer
## The named places at a window's head (decision 854; the store Jeff approved,
## 11-10: Store, Donate, Locker; Hob's Healing): one Tab button each, one lit,
## a click on another lights it and says so (chosen). The words are voice's,
## given by the window. One place alone shows no strip (a counter only serves).
## A tab may carry a picture before its words (TASK 66: a named thing the merchant's counter can
## remake, its picture and its own name, ui-design's C:/dev/review/ui-design/store66/): pictures
## given, the strip shows even for one tab, since the tab names what the rows under it are for.
## The picture's size and its gap to the words are the Tab type's (icon_max_width, h_separation).

signal chosen(index: int)

var current := -1
var _group := ButtonGroup.new()


func _init() -> void:
	theme_type_variation = &"Strip"


## [param names] in order, [param open] lit; one name or none hides the strip.
## [param pictures], when given, one a tab (null for none yet: set_picture fills it when it is drawn).
func set_tabs(names: Array[String], open := 0, pictures: Array[Texture2D] = []) -> void:
	for old in get_children():
		remove_child(old)
		old.queue_free()
	_group = ButtonGroup.new()
	for i in names.size():
		var tab := Button.new()
		tab.theme_type_variation = &"Tab"
		tab.text = names[i]
		if i < pictures.size():
			tab.icon = pictures[i]
		tab.toggle_mode = true
		tab.button_group = _group
		tab.focus_mode = Control.FOCUS_NONE
		tab.pressed.connect(func() -> void: _choose(i))
		add_child(tab)
	visible = names.size() > 1 or not pictures.is_empty() and not names.is_empty()
	current = -1
	if not names.is_empty():
		show_tab(clampi(open, 0, names.size() - 1))


## Lights [param index] without saying so (the window opened a place itself).
func show_tab(index: int) -> void:
	if index < 0 or index >= get_child_count():
		return
	current = index
	(get_child(index) as Button).set_pressed_no_signal(true)


## Tab [param index]'s picture, once it is drawn (an ItemIcons texture arrives a frame or more late).
func set_picture(index: int, picture: Texture2D) -> void:
	if index >= 0 and index < get_child_count():
		(get_child(index) as Button).icon = picture


func names() -> Array[String]:
	var out: Array[String] = []
	for tab in get_children():
		out.append((tab as Button).text)
	return out


func _choose(index: int) -> void:
	if index == current:
		return
	current = index
	chosen.emit(index)
