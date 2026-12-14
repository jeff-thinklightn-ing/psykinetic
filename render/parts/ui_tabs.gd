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
## With pictures, only the open tab shows its words; the others show their picture alone, their words on
## hover: three things' names side by side outrun the store's half and the docked window (the coordinator's
## approval of the store66 sheets, 12-13). The hover is the window's own caption, the one its squares show
## (BarterPanel's Tip, at once, over the thing), not Godot's tooltip: the part says so by hovered.

signal chosen(index: int)
## The pointer on a pictured tab that is not open (its words and rect), or off it ("" words): the window shows its
## caption as for a square (StoreView.square_hovered's way).
signal hovered(index: int, words: String, rect: Rect2)

var current := -1
var _group := ButtonGroup.new()
## Every tab's words as given (a pictured tab not open shows none of its own).
var _names: Array[String] = []
var _pictured := false


func _init() -> void:
	theme_type_variation = &"Strip"


## [param names] in order, [param open] lit; one name or none hides the strip.
## [param pictures], when given, one a tab (null for none yet: set_picture fills it when it is drawn).
func set_tabs(names: Array[String], open := 0, pictures: Array[Texture2D] = []) -> void:
	for old in get_children():
		remove_child(old)
		old.queue_free()
	_group = ButtonGroup.new()
	_names = names.duplicate()
	_pictured = not pictures.is_empty()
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
		tab.mouse_entered.connect(func() -> void: _hover(i, true))
		tab.mouse_exited.connect(func() -> void: _hover(i, false))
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
	_show_words()


## Tab [param index]'s picture, once it is drawn (an ItemIcons texture arrives a frame or more late).
func set_picture(index: int, picture: Texture2D) -> void:
	if index >= 0 and index < get_child_count():
		(get_child(index) as Button).icon = picture


func names() -> Array[String]:
	return _names.duplicate()


func _choose(index: int) -> void:
	if index == current:
		return
	current = index
	_show_words()
	hovered.emit(index, "", Rect2())  # Its words are on it now: no caption.
	chosen.emit(index)


## Pictured tabs: the open one its words, the rest none (hovered gives them). Tabs without pictures keep theirs.
func _show_words() -> void:
	if not _pictured:
		return
	for i in get_child_count():
		var tab := get_child(i) as Button
		tab.text = _names[i] if i == current else ""


## A pictured tab's words over it while the pointer is on it and it is not open.
func _hover(index: int, over: bool) -> void:
	if not _pictured or index >= _names.size():
		return
	var tab := get_child(index) as Button
	if over and index != current:
		hovered.emit(index, _names[index], tab.get_global_rect())
	else:
		hovered.emit(index, "", Rect2())
