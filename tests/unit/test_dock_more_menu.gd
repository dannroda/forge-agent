extends "test_case.gd"
## El menú «⋯» del dock oculta acciones que el host actual no conecta (CONSTRAINTS B.3).

const AgentDock := preload("res://addons/forge_agent/ui/dock/agent_dock.gd")
const SessionModel := preload("res://addons/forge_agent/session/session_model.gd")
const RemoteControlBanner := preload("res://addons/forge_agent/ui/dock/remote_control_banner.gd")


func test_more_menu_hides_unwired_host_actions() -> void:
	var dock := AgentDock.new()
	var menu := MenuButton.new()
	var model := SessionModel.new()
	var banner := RemoteControlBanner.new()
	banner.set(&"_model", model)
	dock.set(&"_more_button", menu)
	dock.set(&"_model", model)
	dock.set(&"_remote_banner", banner)
	var popup := menu.get_popup()
	dock.call(&"_fill_more_menu")
	assert_eq(popup.get_item_index(AgentDock.MORE_RESTART), -1, "sin editor oculta Restart and resume")
	assert_eq(popup.get_item_index(AgentDock.MORE_MCP), -1, "sin señal conectada oculta las secciones de Extensiones")
	assert_eq(popup.get_item_index(AgentDock.MORE_TOOLS), -1, "sin señal conectada oculta Tools")
	assert_eq(popup.get_item_index(AgentDock.MORE_UPDATES), -1, "sin señal conectada oculta Updates")
	assert_true(popup.get_item_index(AgentDock.MORE_SETTINGS) >= 0, "Settings siempre visible")

	var asked: Array[String] = []
	dock.extensions_requested.connect(func(tab: String) -> void: asked.append(tab))
	dock.call(&"_fill_more_menu")
	assert_eq(popup.get_item_text(popup.get_item_index(AgentDock.MORE_SETTINGS)), "Settings and extensions…", "una sola entrada para la ventana")
	for id: int in [AgentDock.MORE_MCP, AgentDock.MORE_TOOLS]:
		assert_true(popup.get_item_index(id) >= 0, "está en el menú")
		dock.call(&"_on_more_selected", id)
	assert_eq(asked, ["MCP", "TOOLS"] as Array[String], "cada una abre su pestaña")
	menu.free()
	banner.free()
	dock.free()
