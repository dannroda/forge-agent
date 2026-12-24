@tool
extends ItemList
## La lista de secciones de la ventana (m21-17). Primero las de Ajustes, con su índice de
## SettingsSection; debajo de un título, las de Extensiones (las pone el plugin: la app aparte no las tiene).

const AgentTheme := preload("../agent_theme.gd")
const I18n := preload("res://addons/anvil_mcp/common/core/i18n.gd")

var _own := 0
var _tabs: TabContainer
## [sin cambios, con cambios]: el transparente mide lo mismo, así los nombres quedan alineados.
var _dots: Array[Texture2D] = []


func _init() -> void:
	custom_minimum_size.x = AgentTheme.px(200)
	# Como en el diseño (m21-17): sin caja, la elegida con fondo, filas más altas.
	add_theme_stylebox_override(&"panel", AgentTheme.panel(Color(0, 0, 0, 0.12), Color.TRANSPARENT, 10.0, 8.0))
	add_theme_stylebox_override(&"selected", AgentTheme.panel(Color(1, 1, 1, 0.09), Color.TRANSPARENT, 8.0, 8.0))
	add_theme_stylebox_override(&"selected_focus", AgentTheme.panel(Color(1, 1, 1, 0.11), Color.TRANSPARENT, 8.0, 8.0))
	add_theme_stylebox_override(&"hovered", AgentTheme.panel(Color(1, 1, 1, 0.05), Color.TRANSPARENT, 8.0, 8.0))
	for style: StringName in [&"focus", &"cursor", &"cursor_unfocused"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	add_theme_constant_override(&"v_separation", AgentTheme.px(10))
	add_theme_color_override(&"guide_color", Color.TRANSPARENT)
	add_theme_constant_override(&"h_separation", AgentTheme.px(8))


func setup(labels: PackedStringArray, accent: Color) -> void:
	set_accent(accent)
	_own = labels.size()
	for label: String in labels:
		add_item(I18n.t(label), _dots[0])


## Los puntos de cambios con el acento guardado; mark() los pone.
func set_accent(accent: Color) -> void:
	_dots = [AgentTheme.dot(Color.TRANSPARENT, 7.0), AgentTheme.dot(accent, 7.0)]


## Un título y una fila por pestaña de `tabs`.
func add_tabs(title: String, tabs: TabContainer) -> void:
	_tabs = tabs
	var header := add_item(title.to_upper(), _dots[0], false)
	set_item_disabled(header, true)
	set_item_custom_fg_color(header, AgentTheme.MUTED)
	for i in tabs.get_tab_count():
		add_item("", _dots[0])
	sync_titles()


## Las cuentas de los títulos («Plugins (3)») cambian al cargar.
func sync_titles() -> void:
	for i in _tabs.get_tab_count():
		set_item_text(index_of_tab(i), _tabs.get_tab_title(i))


func index_of_tab(tab: int) -> int:
	return _own + 1 + tab


## La pestaña de la fila `index`; negativo si es una sección de Ajustes.
func tab_of(index: int) -> int:
	return index - _own - 1


## El punto de una sección con cambios sin guardar, a la izquierda del nombre.
func mark(index: int, changed: bool) -> void:
	set_item_icon(index, _dots[1 if changed else 0])
	set_item_tooltip(index, I18n.t("Changed: not saved yet") if changed else "")


## Apaga las filas de Extensiones cuyo nombre no contiene `needle`. La primera que coincide, o -1.
func filter_tabs(needle: String) -> int:
	var first := -1
	for i in _tabs.get_tab_count() if _tabs else 0:
		var index := index_of_tab(i)
		var found := needle.is_empty() or get_item_text(index).to_lower().contains(needle)
		set_item_disabled(index, not found)
		if found and first < 0:
			first = index
	return first
