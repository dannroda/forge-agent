extends "test_case.gd"
## EditorSync.replace_buffer: reemplazo mínimo, deshacible, conservando el cursor.

const EditorSync := preload("res://addons/forge_agent/editor/editor_sync.gd")

const BASE := "extends Node\n\nvar a := 1\nvar b := 2\n\nfunc _ready() -> void:\n\tpass\n"


func _check(old_text: String, new_text: String, label: String) -> CodeEdit:
	var code_edit := CodeEdit.new()
	code_edit.text = old_text
	code_edit.clear_undo_history()
	EditorSync.replace_buffer(code_edit, new_text)
	assert_eq(code_edit.text, new_text, label)
	code_edit.undo()
	assert_eq(code_edit.text, old_text, label + " (undo en un paso)")
	code_edit.free()
	return null


func test_replace_cases() -> void:
	_check(BASE, BASE.replace("var b := 2", "var b := 3"), "cambio de una línea")
	_check(BASE, BASE.replace("var a := 1\n", ""), "borrado en el medio")
	_check(BASE, BASE.replace("\tpass\n", "\tprint(a)\n\tprint(b)\n"), "más líneas")
	_check(BASE, "signal x\n" + BASE, "inserción al principio")
	_check(BASE, BASE + "func extra() -> void:\n\tpass\n", "inserción al final")
	_check(BASE, BASE.replace("var a := 1\nvar b := 2\n", "var a := 1\nvar c := 0\nvar b := 2\n"), "inserción en el medio")
	_check("a\nb\nc", "a\nb", "borrado de la última línea")
	_check("a\nb\nc", "b\nc", "borrado de la primera línea")
	_check("a", "", "vaciar")
	_check("", "hola\nmundo", "llenar")


func test_caret_moves_with_changes_above() -> void:
	var code_edit := CodeEdit.new()
	code_edit.text = BASE
	code_edit.set_caret_line(6)
	code_edit.set_caret_column(2)
	EditorSync.replace_buffer(code_edit, "signal x\nsignal y\n" + BASE)
	assert_eq(code_edit.get_caret_line(), 8, "el cursor baja 2 líneas")
	assert_eq(code_edit.get_caret_column(), 2, "misma columna")
	code_edit.free()


## Un frame anidado (EditorProgress del scan) no toca EditorFileSystem: las rutas esperan al frame
## de afuera, juntas y sin repetir. Tocarlo ahí crasheaba el editor en _update_script_documentation.
func test_filesystem_update_waits_out_nested_frames() -> void:
	var sync := EditorSync.new()
	sync.call(&"_update_filesystem", "res://a.gd")
	sync.call(&"_update_filesystem", "res://a.gd")
	sync.call(&"_update_filesystem", "res://b.tscn")
	assert_eq(sync.get(&"_pending_fs").keys(), ["res://a.gd", "res://b.tscn"], "encoladas sin repetir")
	sync.set(&"_open_frames", 2)
	sync.call(&"_process", 0.0)
	assert_eq(sync.get(&"_pending_fs").size(), 2, "en el frame anidado no se aplican")
	assert_eq(sync.get(&"_open_frames"), 1, "y se descuenta el frame anidado")
	sync.free()


## Tampoco se sincroniza un script abierto: guardarlo hace que el editor llame a update_file ahí mismo.
func test_sync_waits_out_nested_frames() -> void:
	var sync := EditorSync.new()
	sync.set(&"_open_frames", 2)
	sync.sync_path("res://a.gd")
	assert_eq(sync.get(&"_pending_sync").keys(), ["res://a.gd"], "espera al frame de afuera")
	sync.call(&"_process", 0.0)
	assert_eq(sync.get(&"_pending_sync").size(), 1, "en el frame anidado no se aplica")
	assert_true(sync.get(&"_pending_fs").is_empty(), "ni toca el EditorFileSystem")
	sync.free()
