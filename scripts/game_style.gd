class_name GameStyle
extends RefCounted

const INK := Color("#0c141d")
const PANEL := Color("#172733")
const PAPER := Color("#e8f0e9")
const MUTED := Color("#afc1c9")
const TEAL := Color("#7edcc9")
const AMBER := Color("#ffbb73")
const BORDER := Color("#456374")

static func box(fill: Color, border: Color = Color.TRANSPARENT, padding: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1 if border.a > 0.0 else 0)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style

static func make_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 17
	theme.set_color("font_color", "Label", PAPER)
	for control_type in ["Button", "CheckButton", "LineEdit"]:
		theme.set_color("font_color", control_type, PAPER)
	theme.set_color("font_hover_color", "Button", TEAL)
	theme.set_color("font_pressed_color", "Button", TEAL)
	theme.set_stylebox("normal", "Button", box(PANEL, BORDER, 9))
	theme.set_stylebox("hover", "Button", box(Color("#21404b"), TEAL, 9))
	theme.set_stylebox("pressed", "Button", box(INK, TEAL, 9))
	var focus := box(Color.TRANSPARENT, AMBER)
	focus.draw_center = false
	theme.set_stylebox("focus", "Button", focus)
	theme.set_stylebox("normal", "LineEdit", box(INK, BORDER, 4))
	return theme

static func label(value: String, size: int = 17, color: Color = PAPER) -> Label:
	var node := Label.new()
	node.text = value
	node.add_theme_font_size_override("font_size", size)
	node.add_theme_color_override("font_color", color)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node

static func button(value: String, action: Callable) -> Button:
	var node := Button.new()
	node.text = value
	node.custom_minimum_size.y = 36
	node.pressed.connect(action)
	return node
