@tool
extends RefCounted
## La búsqueda de Ajustes (m21-23): qué filas, tarjetas y títulos quedan a la vista.


## Filtra los hijos de `box`: una tarjeta se filtra por dentro; un título queda si su tarjeta quedó.
## Solo oculta (y lo marca): lo que la lógica de cada sección tenía oculto sigue así, y al vaciar la
## búsqueda vuelve lo que ocultó la búsqueda.
static func filter_box(box: Container, needle: String) -> int:
	var found := 0
	var title: Control = null
	for child: Node in box.get_children():
		if not child is Control:
			continue
		var control := child as Control
		var matches := 0
		if control.has_meta(&"settings_title"):
			title = control
			_filter_hide(control, not needle.is_empty())
			continue
		if control.name.begins_with("Card") and control.get_child_count() > 0 and control.get_child(0) is Container:
			matches = filter_box(control.get_child(0) as Container, needle)
		else:
			matches = 1 if not needle.is_empty() and control.visible and _text_of(control).contains(needle) else 0
			if control.has_meta(&"search_hidden") and not needle.is_empty():
				matches = 1 if _text_of(control).contains(needle) else 0
		_filter_hide(control, not needle.is_empty() and matches == 0)
		if matches > 0 and title:
			_filter_hide(title, false)
		found += matches
	return found


static func _filter_hide(control: Control, hide: bool) -> void:
	if hide and (control.visible or control.has_meta(&"search_hidden")):
		control.set_meta(&"search_hidden", true)
		control.visible = false
	elif not hide and control.has_meta(&"search_hidden"):
		control.remove_meta(&"search_hidden")
		control.visible = true


## true si `item` y sus padres hasta `top` están visibles (un formulario oculto no cuenta).
static func _shown_within(item: Node, top: Node) -> bool:
	var at := item
	while at != null:
		if at is CanvasItem and not (at as CanvasItem).visible and not at.has_meta(&"search_hidden"):
			return false
		if at == top:
			return true
		at = at.get_parent()
	return true


## Todo el texto que se ve en `node` y adentro, en minúsculas.
static func _text_of(node: Node) -> String:
	var parts: PackedStringArray = []
	for item: Node in [node] + node.find_children("*", "", true, false):
		if not _shown_within(item, node):
			continue
		if item is Label or item is Button or item is LinkButton:
			parts.append(str(item.get(&"text")))
		elif item is OptionButton:
			for i in (item as OptionButton).item_count:
				parts.append((item as OptionButton).get_item_text(i))
	return " ".join(parts).to_lower()
