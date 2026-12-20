class_name ArrivalCard
extends Control
## The zone arrival card (decision 660, ui's side; perf's phased zone
## arrival): a crossing's frames are no longer frozen for the rebuild, so
## the view fades to a near-dark and the zone's name is said while the
## builders run over frames. begin(zone_name, line) as the crossing starts:
## the dark (the theme's outline colour at DARK_ALPHA, never black) comes in
## over DARK_IN seconds and the name with it, Alegreya at the title size with
## the text outline and no box, in the banner's band (TASK 85); an optional line
## under it, dim; a short bone rule under them breathes while the build
## runs (no spinner, no bar: the no-bars rule, and nothing to count).
## finish() when Client3D.building turns false: the dark lifts over DARK_OUT
## so the world is back as soon as the rebuild is, and the name stays over
## the world until NAME_HOLD from begin (a sub-second crossing still shows
## a readable name), then fades over NAME_OUT. begin() while the card is up
## (a link straight back, a death mid-arrival) restarts the name from the
## dark's current alpha, no flash. Input is held by perf's side; the card
## ignores the mouse. It advances itself each frame (advance); nothing
## lengthens the crossing. Presentation only. say(name) shows a name the
## same way with no dark and no rule (a named room entered, a zone crossed
## with no phased rebuild; decision 665, ui's side): at once when nothing
## shows, else after the name showing has left, never over it; a name
## already showing is not said again.

const DARK_ALPHA := 0.92
const DARK_IN := 0.2
const DARK_OUT := 0.3
## Seconds from begin the name stays at least; and its fade after.
const NAME_HOLD := 1.5
const NAME_OUT := 0.4
const BREATH_PERIOD := 1.6
## Where the name sits: this far down the screen, the found-place banner's band (Gains.BANNER_AT), so a name and a
## banner share one line, the card first and the banner after it (TASK 85: a third down was the player's own head).
const NAME_TOP := Gains.BANNER_AT
const RULE_SIZE := Vector2(160.0, 4.0)
## 660 amended (12): after finish() the card stays up until [member steady_when] says the view has drawn steadily, or this long
## (seconds) from finish(), whichever is first; then the dark lifts and [signal lifted] says how.
const HOLD_CAP := 2.5

## Told once at the lift: "steady" (steady_when said so) or "cap" (HOLD_CAP ran out), and how long the card was held (msec).
signal lifted(how: String, held_msec: int)
## Whether the view is steady (Main sets it from Client3D.steady_frames); invalid for none, and the card lifts at finish() as before.
var steady_when: Callable
## True from finish() until the lift (Main keeps the player's hands and the arrival shelter through it).
var holding := false
var _hold := 0.0

## True from begin() until the name has faded.
var showing := false
var zone_name := ""
var _building := false
## The dark's alpha now; kept across a begin() while up.
var _dark := 0.0
## Seconds since begin, and since-time of finish (-1 while building).
var _since := 0.0
var _finished_at := -1.0
## A name to say once the one showing has left (say).
var _next := ""

var _dark_rect: ColorRect
var _column: VBoxContainer
var _name: Label
var _line: Label
var _rule: ColorRect


func _init() -> void:
	name = "ArrivalCard"
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 50  # Above every panel of the HUD.


func _ready() -> void:
	_dark_rect = ColorRect.new()
	_dark_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dark_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dark_rect)
	_column = VBoxContainer.new()
	_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_column.anchor_top = NAME_TOP
	_column.anchor_bottom = NAME_TOP
	_column.grow_vertical = Control.GROW_DIRECTION_BOTH
	_column.alignment = BoxContainer.ALIGNMENT_CENTER
	_column.add_theme_constant_override("separation", UiTheme.constant("row"))
	add_child(_column)
	_name = Label.new()
	_name.theme_type_variation = &"Title"
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.add_theme_color_override("font_outline_color", UiTheme.color("outline"))
	_name.add_theme_constant_override("outline_size", UiTheme.constant("outline"))
	_column.add_child(_name)
	_line = Label.new()
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.add_theme_color_override("font_color", UiTheme.color("text_dim"))
	_line.add_theme_color_override("font_outline_color", UiTheme.color("outline"))
	_line.add_theme_constant_override("outline_size", UiTheme.constant("outline"))
	_line.visible = false
	_column.add_child(_line)
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_column.add_child(centre)
	_rule = ColorRect.new()
	_rule.custom_minimum_size = RULE_SIZE
	_rule.color = UiTheme.color("text")
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.add_child(_rule)
	_apply()


func _process(delta: float) -> void:
	advance(delta)


## A crossing into [param zone] starts: the dark comes in (from where it
## is, if the card is up) and the name is said; [param line] under it when
## given. The name is the zone's display name, as the map shows it, never
## a level id (Main.zone_display_name); "" says no name.
func begin(zone: String, line := "") -> void:
	zone_name = zone.strip_edges()
	showing = true
	_building = true
	_since = 0.0
	_finished_at = -1.0
	_next = ""
	holding = false
	visible = true
	if _name != null:
		_name.text = zone_name
		_line.text = line.strip_edges()
		_line.visible = not _line.text.is_empty()
	_apply()


## [param text] said mid-screen as a zone's name is, with no dark: now if
## nothing shows, else once the name showing has left; nothing for "" or
## for the name showing already.
func say(text: String) -> void:
	var said := text.strip_edges()
	if said.is_empty():
		return
	if showing:
		if said != zone_name:
			_next = said
		return
	zone_name = said
	showing = true
	_building = false
	_since = 0.0
	_finished_at = 0.0
	_dark = 0.0
	visible = true
	if _name != null:
		_name.text = zone_name
		_line.text = ""
		_line.visible = false
	_apply()


## The name showing becomes [param text] in place, with no second card (665 amended: a player
## arriving inside a named room is told the room's name, not the zone's and then the room's);
## nothing when no card shows or it already reads so. A name queued behind it that is the
## same is dropped.
func retitle(text: String) -> void:
	var said := text.strip_edges()
	if not showing or said.is_empty() or said == zone_name:
		return
	zone_name = said
	if _next == said:
		_next = ""
	if _name != null:
		_name.text = zone_name


## The rebuild is done: with a [member steady_when] to ask, the card holds (dark and name as they are) till it says steady or
## HOLD_CAP runs out, then lifts (advance); with none, the dark lifts at once, the name staying its while. True when it
## is holding (the caller then waits for [signal lifted]).
func finish() -> bool:
	if not showing or not _building:
		return false
	if steady_when.is_valid():
		holding = true
		_hold = 0.0
		return true
	_building = false
	_finished_at = _since
	return false


## [param delta] seconds on: the dark in or out, the name's time, the rule's breath.
func advance(delta: float) -> void:
	if not showing:
		return
	_since += delta
	if holding:
		_hold += delta
		var steady: bool = steady_when.is_valid() and bool(steady_when.call())
		if steady or _hold >= HOLD_CAP or not steady_when.is_valid():
			holding = false
			_building = false
			_finished_at = _since
			lifted.emit("steady" if steady else "cap", roundi(_hold * 1000.0))
	if _building:
		_dark = minf(DARK_ALPHA, _dark + delta / DARK_IN * DARK_ALPHA)
	else:
		_dark = maxf(0.0, _dark - delta / DARK_OUT * DARK_ALPHA)
	if not _building and _dark <= 0.0 and name_alpha() <= 0.0:
		showing = false
		visible = false
		if not _next.is_empty():
			var next := _next
			_next = ""
			say(next)
			return
	_apply()


## The name's alpha now.
func name_alpha() -> float:
	return name_alpha_at(_since, _finished_at)


## The name's alpha [param since] seconds from begin, finish() called at
## [param finished_at] (-1 for not yet): in with the dark over DARK_IN; held
## until NAME_HOLD or until the dark has lifted, whichever is later; then
## out over NAME_OUT.
static func name_alpha_at(since: float, finished_at: float) -> float:
	var alpha := clampf(since / DARK_IN, 0.0, 1.0)
	if finished_at >= 0.0:
		var leave := maxf(NAME_HOLD, finished_at + DARK_OUT)
		if since > leave:
			alpha = minf(alpha, clampf(1.0 - (since - leave) / NAME_OUT, 0.0, 1.0))
	return alpha


## The rule's breath: 0.5 to 0.9 and back each BREATH_PERIOD.
static func breath_at(since: float) -> float:
	return 0.7 + 0.2 * sin(TAU * since / BREATH_PERIOD)


func _apply() -> void:
	if _dark_rect == null:
		return
	var outline := UiTheme.color("outline")
	_dark_rect.color = Color(outline.r, outline.g, outline.b, _dark)
	var alpha := name_alpha()
	_name.modulate = Color(1, 1, 1, alpha)
	_line.modulate = Color(1, 1, 1, alpha)
	# The rule breathes while the build runs and goes with the dark.
	_rule.modulate = Color(1, 1, 1, breath_at(_since) * (_dark / DARK_ALPHA) if _building or _dark > 0.0 else 0.0)
