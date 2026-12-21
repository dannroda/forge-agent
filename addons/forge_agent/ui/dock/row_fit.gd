@tool
extends RefCounted
## Cortar con «…» los selectores de la fila del composer cuando no entra (m12-52): el agente, el
## modelo y el modo. Sin estado: el composer decide el nivel y cuánto mide cada uno.

const AgentTheme := preload("../agent_theme.gd")


## Con overrun el texto deja de contar en el mínimo del botón: solo en los últimos niveles. `button`
## puede ser null (sin selector de agente, fuera del dock); `shown` false lo esconde.
static func clip(button: Button, clipped: bool, clipped_min: float, shown := true) -> void:
	if button == null:
		return
	button.visible = shown
	button.clip_text = clipped
	button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS if clipped else TextServer.OVERRUN_NO_TRIMMING
	button.custom_minimum_size.x = AgentTheme.px(clipped_min) if clipped else 0.0
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL if clipped else Control.SIZE_FILL


## Ancho de un selector con el texto entero o cortado con «…» (al menos `clipped_min` px sin escalar),
## sin importar cómo está ahora: con clip_text el texto no cuenta en su mínimo.
static func option_width(button: Button, clipped: bool, clipped_min: float) -> float:
	var font := button.get_theme_font(&"font")
	var font_size := button.get_theme_font_size(&"font_size")
	var text_width := font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var current := button.get_minimum_size().x
	var bare := current if button.clip_text else current - text_width
	return maxf(bare, AgentTheme.px(clipped_min)) if clipped else bare + text_width
