extends "test_case.gd"
## OpenTabs: las pestañas abiertas se guardan mientras el editor corre y, si no se cerró bien, al
## volver se ofrece reabrirlas.

const OpenTabs := preload("res://addons/forge_agent/session/open_tabs.gd")
const RestartResume := preload("res://addons/forge_agent/session/restart_resume.gd")


func test_saved_while_open_and_removed_on_clean_exit() -> void:
	var dir := ProjectSettings.globalize_path("user://open_tabs_test")
	DirAccess.remove_absolute(dir.path_join(OpenTabs.FILE))
	var tabs := [RestartResume.tab_entry("s1", "abc", "Gameplay", 0, "", {}, false, true)]
	var watch := OpenTabs.new(dir, func() -> Array: return tabs)
	watch.save()
	assert_eq(OpenTabs.left_over(dir).size(), 1, "guardadas mientras corre")
	assert_eq(str(OpenTabs.left_over(dir)[0].session_id), "abc", "con su sesión")
	var tree := Engine.get_main_loop() as SceneTree
	tree.root.add_child(watch)
	await tree.process_frame
	tree.root.remove_child(watch)
	assert_eq(OpenTabs.left_over(dir), [], "un cierre bien hecho las borra")
	watch.save()
	assert_eq(OpenTabs.left_over(dir), [], "sin cambios no reescribe")
	tabs = []
	watch.free()


func test_offer_without_left_over_continues() -> void:
	var dir := ProjectSettings.globalize_path("user://open_tabs_test_empty")
	DirAccess.remove_absolute(dir.path_join(OpenTabs.FILE))
	var watch := OpenTabs.new(dir, func() -> Array: return [])
	var calls: Array[String] = []
	watch.offer(func(_resume: Dictionary, _messages: PackedStringArray) -> void: calls.append("reopen"), func() -> void: calls.append("continue"))
	assert_eq(calls, ["continue"] as Array[String], "sin un cierre inesperado sigue como siempre")
	watch.free()


func test_question_names_labeled_tabs() -> void:
	var tabs := [RestartResume.tab_entry("s1", "a", "Gameplay", 0, "", {}, false, true), RestartResume.tab_entry("s2", "b", "", 0, "", {}, false, false)]
	var text := OpenTabs.question(tabs)
	assert_true(text.contains("2") and text.contains("«Gameplay»"), "cuántas y los nombres propios")
