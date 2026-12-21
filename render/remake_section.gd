class_name RemakeSection
extends VBoxContainer
## The smith's remaking in a keeper's window (TASK 66; ui-design's store66 mock, C:/dev/review/ui-design/store66/; the coordinator's ruling A:
## in the store window and in the docked person window a click on a merchant opens). "To remake", a tab a named thing (its picture and, on
## the open one, its own name), the open thing's targets as squares with the fee chip, the picked target's Fee, what it takes From the town and the
## one order, "Remake"; then "At the forge" for work in hand and work ready. It only draws: BarterPanel hands it a state (remake_state's shape)
## and gets clicks back. A refusal is the cause in rust (the Fee's figure, the town's lack), the order unlit, the squares untouched (854: never
## greyed). Every look is the theme's: no override, colour, font or size here.

## A press on a square: its kind ("target", "ready", "working") and key.
signal square_pressed(kind: String, key: Variant)
## The pointer on a square (its kind, key, words and rect), or off it ("" words).
signal square_hovered(kind: String, key: Variant, words: String, rect: Rect2)
## A thing's tab pressed (its pack slot).
signal tab_pressed(slot: int)
## The Remake order pressed.
signal order_pressed

## Where an item's picture comes from: Callable(item id) -> Texture2D or null.
var icon_of: Callable

var _head: Label
var _tabs: UiTabs
var _slots: Array[int] = []
var _targets: HFlowContainer
var _fee_block: VBoxContainer
## The Fee and From the town rows: one line side by side in the docked window (wrapping to a second only when the materials will not fit the
## width, the coordinator's B, 12-15), two lines in the store window's narrow block.
var _fee_flow: HFlowContainer
var _fee_word: Label
var _fee_row: HBoxContainer
var _fee_price: UiPrice
var _from_row: HBoxContainer
var _from_chips: HBoxContainer
var _order: Button
var _forge_head: Label
var _forge: HFlowContainer


## One square (UiSlot): what it stands for ("target", "working", "ready").
class Square:
	extends UiSlot
	var kind := ""
	var key: Variant
	var words := ""


	## What the chip shows ("" while it is not shown), read without asking for it: UiSlot.price() turns the chip on, so a reader that took the
	## price of a ready square left a blank coin at its corner (perf's t66c_ready, 12-15).
	func chip_words() -> String:
		return _price.shown() if _price.visible else ""


func _init() -> void:
	theme_type_variation = &"Stack"
	visible = false
	_head = Label.new()
	_head.theme_type_variation = &"Subhead"
	add_child(_head)
	_tabs = UiTabs.new()
	_tabs.chosen.connect(func(index: int) -> void:
		if index >= 0 and index < _slots.size():
			tab_pressed.emit(_slots[index]))
	# A closed pictured tab's name is the store's own caption over it (854 amended (12): UiTabs.hovered), as a square's words are.
	_tabs.hovered.connect(func(index: int, words: String, rect: Rect2) -> void: square_hovered.emit("tab", index, words, rect))
	add_child(_tabs)
	_targets = HFlowContainer.new()
	_targets.theme_type_variation = &"Squares"
	add_child(_targets)
	_fee_block = VBoxContainer.new()
	_fee_flow = HFlowContainer.new()
	_fee_flow.theme_type_variation = &"Squares"
	_fee_block.add_child(_fee_flow)
	_fee_row = HBoxContainer.new()
	_fee_row.theme_type_variation = &"Strip"
	_fee_flow.add_child(_fee_row)
	_fee_word = Label.new()
	_fee_word.theme_type_variation = &"Subhead"  # The mock's bold sans in the dim ink (ui-design, TASK 104): Caption read the smallest words in the window.
	_fee_word.text = BarterPanel.REMAKE_FEE
	_fee_row.add_child(_fee_word)
	_fee_price = UiPrice.new()
	_fee_row.add_child(_fee_price)
	_from_row = HBoxContainer.new()
	_from_row.theme_type_variation = &"Strip"
	_fee_flow.add_child(_from_row)
	var from_word := Label.new()
	from_word.theme_type_variation = &"Subhead"
	from_word.text = BarterPanel.REMAKE_FROM
	_from_row.add_child(from_word)
	_from_chips = HBoxContainer.new()
	_from_chips.theme_type_variation = &"Strip"
	_from_row.add_child(_from_chips)
	_order = Button.new()
	_order.text = BarterPanel.REMAKE_ORDER
	_order.focus_mode = Control.FOCUS_NONE
	_order.pressed.connect(func() -> void: order_pressed.emit())
	_fee_block.add_child(_order)
	_targets.add_child(_fee_block)  # Held here between draws: re-added last, beside the final row (the store) or under the rows (the docked window).
	_forge_head = Label.new()
	_forge_head.theme_type_variation = &"Subhead"
	add_child(_forge_head)
	_forge = HFlowContainer.new()
	_forge.theme_type_variation = &"Squares"
	add_child(_forge)


## [param remake] drawn (BarterPanel.remake_state's shape) [param columns] squares a line of [param side] units with [param gap] between;
## [param inline] puts the Fee block beside the last row of targets (the store window), else under them, one line wide (the docked window).
func show_state(remake: Dictionary, columns: int, side: float, gap: float, inline: bool) -> void:
	visible = not remake.is_empty()
	if remake.is_empty():
		return
	var column := columns * (side + gap) - gap
	var things: Array = remake.get("things", [])
	var targets: Array = remake.get("targets", [])
	var forge: Array = remake.get("forge", [])
	_head.text = str(remake.get("head", ""))
	_head.visible = not things.is_empty()
	_slots.clear()
	var names: Array[String] = []
	var pictures: Array[Texture2D] = []  # One a tab (ui-design's 854 amended (10)): the thing's own picture, null till drawn (the window draws again when it is).
	var open := 0
	for each: Variant in things:
		var thing: Dictionary = each
		if bool(thing.get("open", false)):
			open = names.size()
		_slots.append(int(str(thing.get("id", "-1"))))
		names.append(str(thing.get("text", "")))
		var thing_item := str(thing.get("item", ""))
		pictures.append(icon_of.call(thing_item) if icon_of.is_valid() and not thing_item.is_empty() else null)
	_tabs.set_tabs(names, open, pictures)  # The open tab shows its words, the rest their picture alone (854 amended (11)).
	_targets.custom_minimum_size = Vector2(column, 0)
	_targets.visible = not targets.is_empty()
	for child: Node in _targets.get_children():
		_targets.remove_child(child)
		if child != _fee_block:
			child.queue_free()
	for each: Variant in targets:
		_targets.add_child(_square(each))
	if _fee_block.get_parent() != null:
		_fee_block.get_parent().remove_child(_fee_block)
	_fee_block.visible = not targets.is_empty()
	_targets.add_child(_fee_block)  # Never parentless: held in the targets' flow, moved by the branch below when there are targets.
	if not targets.is_empty():
		_fee_price.set_gold(int(remake.get("fee", 0)), bool(remake.get("fee_short", false)))
		for chip: Node in _from_chips.get_children():
			_from_chips.remove_child(chip)
			chip.queue_free()
		for each: Variant in remake.get("from", []):
			var material: Dictionary = each
			var picture: Texture2D = icon_of.call(str(material.get("item", ""))) if icon_of.is_valid() else null
			var chip := UiPrice.new()
			chip.set_kind(picture, int(material.get("count", 0)), bool(material.get("short", false)))
			_from_chips.add_child(chip)
		_order.disabled = not bool(remake.get("lit", false))
		_hold_rows(inline)
		_fee_block.custom_minimum_size = Vector2(2.0 * side + gap, side) if inline else Vector2(column, 0)
		_fee_block.size_flags_horizontal = Control.SIZE_FILL if inline else Control.SIZE_EXPAND_FILL
		if not inline:
			_targets.remove_child(_fee_block)
			add_child(_fee_block)
			move_child(_fee_block, _targets.get_index() + 1)
	_forge_head.text = str(remake.get("forge_head", ""))
	_forge_head.visible = not forge.is_empty()
	_forge.custom_minimum_size = Vector2(column, 0)
	_forge.visible = not forge.is_empty()
	for child: Node in _forge.get_children():
		_forge.remove_child(child)
		child.queue_free()
	for each: Variant in forge:
		_forge.add_child(_square(each))


## The Fee and From rows where [param inline] wants them: the store's block (two lines, the Fee's chip at the right edge) else the docked window's one flowing line.
func _hold_rows(inline: bool) -> void:
	var parent: Node = _fee_block if inline else _fee_flow
	for row: Control in [_fee_row, _from_row]:
		if row.get_parent() != parent:
			row.get_parent().remove_child(row)
			parent.add_child(row)
	_fee_flow.visible = not inline
	_fee_word.size_flags_horizontal = Control.SIZE_EXPAND_FILL if inline else Control.SIZE_FILL
	_fee_block.move_child(_order, -1)


func _square(each: Variant) -> Square:
	var spec: Dictionary = each
	var square := Square.new()
	square.kind = str(spec.get("kind", ""))
	square.key = spec.get("key")
	square.words = str(spec.get("words", ""))
	square.pressed.connect(func(_slot: UiSlot) -> void: square_pressed.emit(square.kind, square.key))
	square.mouse_entered.connect(func() -> void: square_hovered.emit(square.kind, square.key, square.words, square.get_global_rect()))
	square.mouse_exited.connect(func() -> void: square_hovered.emit(square.kind, square.key, "", Rect2()))
	var item := str(spec.get("item", ""))
	var picture: Texture2D = icon_of.call(item) if icon_of.is_valid() and not item.is_empty() else null
	square.set_picture(picture)
	if picture == null and not item.is_empty():
		var name := Label.new()  # No picture (headless, not drawn yet): the short name.
		name.set_anchors_preset(Control.PRESET_FULL_RECT)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name.autowrap_mode = TextServer.AUTOWRAP_WORD
		name.theme_type_variation = &"Caption"
		name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name.text = Items.short_of(item)
		square.add_child(name)
	match square.kind:
		"target":
			square.price().set_gold(int(spec.get("price", 0)), bool(spec.get("short", false)))
			square.set_state("picked" if bool(spec.get("picked", false)) else "rest")
		"working":
			square.price().set_time(str(spec.get("time", "")))
			square.set_state("in_hand")
		"ready":
			square.set_state("ready")
	return square


## The Fee block (the Fee line, what the town gives and the Remake order), for a scroll to bring into view.
func fee_block() -> Control:
	return _fee_block


## The section as drawn (tests): {shown, tabs, targets ("to_id price picked"), fee, from, order_lit, forge ("kind key")}.
func shown() -> Dictionary:
	var out := {"shown": visible, "tabs": _tabs.names(), "targets": [], "fee": "", "from": [], "order_lit": false, "forge": []}
	if not visible:
		return out
	for square: Node in _targets.get_children():
		if square is Square and not square.is_queued_for_deletion():
			out["targets"].append("%s %s %s" % [(square as Square).key, (square as Square).price().amount, (square as Square).state == "picked"])
	out["fee"] = _fee_price.shown()
	for chip: Node in _from_chips.get_children():
		if not chip.is_queued_for_deletion():
			out["from"].append((chip as UiPrice).shown())
	out["order_lit"] = not _order.disabled
	for square: Node in _forge.get_children():
		if square is Square and not square.is_queued_for_deletion():
			out["forge"].append("%s %s" % [(square as Square).kind, (square as Square).key])
	return out


## The forge's squares as drawn (tests, tours): [{kind, key, words, chip, state}], chip the words its chip shows ("" for none). Read it here, never
## through a square's price(): that turns the chip on, and a ready square carries the corner mark alone (docked-forge-1080).
func forge_squares() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for square: Node in _forge.get_children():
		if square is Square and not square.is_queued_for_deletion():
			out.append({"kind": (square as Square).kind, "key": (square as Square).key, "words": (square as Square).words,
				"chip": (square as Square).chip_words(), "state": (square as Square).state})
	return out


## The Fee's chip (tests): whether it is in rust.
func fee_short() -> bool:
	return _fee_price.short


## The material chips (tests).
func from_chips() -> Array[UiPrice]:
	var out: Array[UiPrice] = []
	for chip: Node in _from_chips.get_children():
		if not chip.is_queued_for_deletion():
			out.append(chip as UiPrice)
	return out
