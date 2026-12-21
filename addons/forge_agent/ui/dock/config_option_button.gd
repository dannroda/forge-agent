@tool
extends OptionButton
## Selector del composer para una configOption del agente (el modelo, el esfuerzo): se llena con la
## opción y avisa qué valor se eligió, con el id de la opción.

signal value_chosen(option_id: String, value: String)

## El id de la opción que muestra; el que trae la opción o, si no trae, el de `_init`.
var option_id: String
var _values: PackedStringArray = []


func _init(tooltip: String = "", default_id: String = "") -> void:
	flat = true
	fit_to_longest_item = false
	tooltip_text = tooltip
	visible = false
	option_id = default_id
	item_selected.connect(func(index: int) -> void: value_chosen.emit(option_id, _values[index]))


## Llena el selector con `option` ({} lo vacía). `label_of(item, items) -> String` da el texto de
## cada valor; si difiere del nombre, el nombre va al tooltip (si no, la descripción).
func fill(option: Dictionary, label_of: Callable) -> void:
	clear()
	_values.clear()
	option_id = str(option.get("id", option_id))
	var current := str(option.get("currentValue", ""))
	var items: Variant = option.get("options", [])
	for item: Variant in items if items is Array else []:
		if not item is Dictionary:
			continue
		_values.append(str(item.get("value", "")))
		var name := str(item.get("name", item.get("value", "")))
		var label: String = label_of.call(item, items)
		add_item(label)
		set_item_tooltip(item_count - 1, name if label != name else str(item.get("description", "")))
		if _values[-1] == current:
			select(item_count - 1)


func has_values() -> bool:
	return not _values.is_empty()
