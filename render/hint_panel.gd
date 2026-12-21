class_name HintPanel
extends PanelContainer
## The controls, in the theme's plain pane (TASK 104, ui-design's hints104 mock: a newcomer reads down a column): the head "Controls" and the
## shared close, a fine rule, then five groups in three columns, each under its name, a line a row: the key in a UiKeyCap in a column of its
## own, the words at one left edge. H shows and hides it (Main; remembered in settings.cfg as hints=). Sizes in the HUD's 3840 x 2160
## units; the look is the shared theme's (UiTheme, docs/ui_style.md), this script sets no colour, font or size of its own beyond a
## words column's width.

## The close was pressed (Main hides the list as H does and remembers it).
signal close_asked

## The groups' names (voice, 12-20). Main.hint_rows() tags each line with one.
const MOVING := "Moving"
const TALKING := "Talking"
const FIGHTING := "Fighting"
const THINGS := "Your things"
const WINDOWS := "Windows and more"
## The columns, left to right, the groups each holds (the most read at the left).
const COLUMNS: Array = [[MOVING, TALKING], [FIGHTING], [THINGS, WINDOWS]]
## What a words column takes before it wraps, in HUD units.
const WORDS_WIDTH := 560.0

var _columns: Array[GridContainer] = []
var _rows: Array[Array] = []
var _lines: Array[String] = []
var _title: Label
var _close: UiClose


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP  # 845: a click on the list stays on the list, never a walk.
	position = Vector2(UiTheme.constant("margin"), 110)
	var stack := VBoxContainer.new()
	stack.theme_type_variation = &"Stack"
	add_child(stack)
	var head := HBoxContainer.new()
	head.theme_type_variation = &"Strip"
	stack.add_child(head)
	_title = Label.new()
	_title.theme_type_variation = &"Title"
	_title.text = "Controls"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_close = UiClose.new()
	_close.pressed.connect(func() -> void: close_asked.emit())
	head.add_child(_close)
	var rule := HSeparator.new()
	rule.theme_type_variation = &"HeadRule"
	stack.add_child(rule)
	var columns := HBoxContainer.new()
	columns.theme_type_variation = &"KeyGroups"
	stack.add_child(columns)
	for i in COLUMNS.size():
		var column := GridContainer.new()
		column.columns = 2
		column.theme_type_variation = &"Squares"
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		columns.add_child(column)
		_columns.append(column)
	if not _rows.is_empty():
		_fill()


## [param rows], each [group, "key<TAB>what it does"] (Main.hint_rows): the lines laid out under their groups.
func set_rows(rows: Array[Array]) -> void:
	if rows == _rows:
		return
	_rows = rows.duplicate(true)
	_lines.clear()
	for row: Array in _rows:
		_lines.append(str(row[1]))
	if not _columns.is_empty():
		_fill()


func _fill() -> void:
	for column in _columns:
		for child in column.get_children():
			column.remove_child(child)
			child.queue_free()
	for i in COLUMNS.size():
		for group: String in COLUMNS[i]:
			var lines: Array[String] = []
			for row: Array in _rows:
				if str(row[0]) == group:
					lines.append(str(row[1]))
			if lines.is_empty():
				continue
			_group(_columns[i], group, lines)
	reset_size()


## One group in its column's grid: its name in the Subhead on a row of its own, then a row a line (the cap, the words). The column is
## one grid, so every cap in it shares one width; the name rides in a holder that adds no width of its own, running on over the words' column.
func _group(column: GridContainer, group: String, lines: Array[String]) -> void:
	var holder := Control.new()
	holder.set_meta("group", group)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := Label.new()
	title.theme_type_variation = &"Subhead"
	title.text = group
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(title)
	holder.custom_minimum_size = Vector2(0, title.get_combined_minimum_size().y)
	column.add_child(holder)
	var gap := Control.new()
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gap)
	for line in lines:
		var parts := line.split("\t", true, 1)
		var cap := UiKeyCap.new()
		cap.set_key(parts[0])
		cap.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		cap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		column.add_child(cap)
		var words := Label.new()
		words.theme_type_variation = &"HintWords"
		words.text = parts[1] if parts.size() > 1 else ""
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.custom_minimum_size = Vector2(WORDS_WIDTH, 0)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(words)


## Each line "key<TAB>what" in the order shown (tests, the HUD's list).
func lines() -> Array[String]:
	return _lines.duplicate()


## The groups shown, in the columns' reading order (tests).
func groups_shown() -> Array[String]:
	var out: Array[String] = []
	for column in _columns:
		for child in column.get_children():
			if child.has_meta("group"):
				out.append(str(child.get_meta("group")))
	return out


## The lines a column holds, as "key<TAB>what" (tests).
func column_lines(index: int) -> Array[String]:
	var out: Array[String] = []
	var kids := _columns[index].get_children()
	for i in range(0, kids.size(), 2):
		if kids[i] is UiKeyCap:
			out.append("%s\t%s" % [(kids[i] as UiKeyCap).key, (kids[i + 1] as Label).text])
	return out
