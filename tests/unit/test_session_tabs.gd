extends "test_case.gd"
## Pestañas de sesión (m7-44): marcas y avisos de las sesiones que esperan al usuario.

const AgentTheme := preload("res://addons/forge_agent/ui/agent_theme.gd")
const SessionTabs := preload("res://addons/forge_agent/ui/dock/session_tabs.gd")
const SessionModel := preload("res://addons/forge_agent/session/session_model.gd")
const PermissionRequest := preload("res://addons/forge_agent/session/permission_request.gd")


## m12-19: un toast por sesión mientras siga esperando; responder lo habilita de nuevo.
func test_one_toast_per_waiting_session() -> void:
	var tabs := SessionTabs.new()
	var model := SessionModel.new()
	tabs.add_session("s1", Control.new(), model, "Session 1")
	var first := PermissionRequest.new()
	model.add_permission(first)
	model.add_permission(PermissionRequest.new())
	assert_true(tabs.call(&"_claim_toast", "s1"), "el primer pedido avisa")
	assert_false(tabs.call(&"_claim_toast", "s1"), "el segundo, con el primero sin responder, no apila otro")
	first.cancel()
	assert_false(tabs.call(&"_claim_toast", "s1"), "todavía espera el segundo")
	model.cancel_pending_permissions()
	assert_true(tabs.call(&"_claim_toast", "s1"), "respondido todo, el próximo pedido avisa de nuevo")
	tabs.free()


## m12-45: la pestaña de una copia lleva un ícono (o «⎘» sin el tema del editor) y la rama en el
## tooltip, no un sufijo en el nombre.
func test_copy_tab_is_marked() -> void:
	var tabs := SessionTabs.new()
	tabs.add_session("s1", Control.new(), SessionModel.new(), "Session 1")
	tabs.add_session("s2", Control.new(), SessionModel.new(), "Session 2")
	tabs.set_copy("s2", "Works in a separate copy of the project · branch agent/copy-1")
	var bar: TabBar = tabs.get(&"_bar")
	assert_true(bar.get_tab_icon(1) != null or bar.get_tab_title(1).begins_with("⎘ "), "marcada · %s" % bar.get_tab_title(1))
	assert_true(bar.get_tab_title(1).ends_with("Session 2"), "el nombre entero, sin sufijo")
	assert_true(bar.get_tab_tooltip(1).contains("branch agent/copy-1"), "la rama en el tooltip · " + bar.get_tab_tooltip(1))
	assert_true(not tabs.is_copy("s1") and bar.get_tab_title(0) == "Session 1", "la otra no")
	tabs.remove_session("s2")
	assert_false(tabs.is_copy("s2"), "al cerrarla se olvida")
	tabs.free()


class _Dock extends Control:
	var stops := 0
	var starts := 0
	var can_stop := true
	func stop_session() -> bool:
		stops += 1
		return can_stop
	func start_session() -> void:
		starts += 1


## Todas las pestañas se cierran mientras quede otra, la primera también: se detiene y se oculta, y
## el próximo «+» la vuelve a mostrar al final con una sesión nueva. Sola, ninguna lleva X.
func test_first_tab_closes_and_is_reused() -> void:
	var tabs := SessionTabs.new()
	var first := _Dock.new()
	tabs.add_session("s1", first, SessionModel.new(), "Session 1")
	var bar: TabBar = tabs.get(&"_bar")
	assert_true(bar.get_tab_button_icon(0) == null, "sola, sin X")
	assert_true((tabs.get(&"_row") as Control).visible, "la fila se ve igual: su «+» es el único")
	tabs.add_session("s2", Control.new(), SessionModel.new(), "Session 2")
	var close_icon := AgentTheme.icon(&"Close")  # null sin el tema del editor: el ícono lo mira sessions_check
	assert_true(bar.get_tab_button_icon(0) == close_icon and bar.get_tab_button_icon(1) == close_icon, "con dos, X en las dos")
	assert_eq(bar.get_tab_title(0), "Session 1", "sin pin ni marca")
	var model: SessionModel = tabs.get(&"_models")["s1"]
	var request := PermissionRequest.new()
	model.add_permission(request)
	var icon := bar.get_tab_icon(0)
	assert_true(bar.get_tab_title(0).begins_with("⚠ ") and icon != null and icon.get_image().get_pixel(icon.get_height() / 2, icon.get_height() / 2).is_equal_approx(tabs.accent), "esperando: ⚠ y el punto en el acento (m21-03)")
	request.cancel()
	first.can_stop = false  # corre el One-shot
	tabs.select("s1")
	bar.tab_button_pressed.emit(0)
	assert_eq(tabs.ids(), PackedStringArray(["s1", "s2"]), "si no se puede detener, no se cierra")
	first.can_stop = true
	var closed: Array[String] = []
	tabs.close_requested.connect(func(id: String) -> void: closed.append(id))
	bar.tab_button_pressed.emit(0)
	assert_eq(tabs.ids(), PackedStringArray(["s2"]), "la primera se cerró")
	assert_true(closed.is_empty() and first.stops == 2, "la detuvo su dock, no el plugin")
	assert_eq(tabs.active_id(), "s2", "queda elegida la otra")
	assert_true(bar.get_tab_button_icon(1) == null, "sola, la otra pierde la X")
	var asked: Array[bool] = []
	tabs.new_session_requested.connect(func(in_copy: bool) -> void: asked.append(in_copy))
	(tabs.find_child("NewSessionTabButton", true, false) as Button).pressed.emit()
	assert_true(asked.is_empty() and first.starts == 1, "«+» reusa la primera con una sesión nueva")
	assert_eq(tabs.ids(), PackedStringArray(["s2", "s1"]), "al final")
	assert_eq(tabs.active_id(), "s1", "y elegida")
	(tabs.find_child("NewSessionTabButton", true, false) as Button).pressed.emit()
	assert_eq(asked, [false] as Array[bool], "con todas abiertas, «+» pide otra")
	bar.tab_button_pressed.emit(0)
	assert_eq(closed, ["s2"] as Array[String], "las demás las cierra el plugin")
	tabs.free()


## m11-40: con el editor sin foco, un turno que termina o una espera avisan fuera del editor (una vez
## por espera, nunca un turno cancelado ni con el ajuste apagado); con foco, nada.
func test_notifies_outside_when_unfocused() -> void:
	const DesktopNotifier := preload("res://addons/forge_agent/editor/desktop_notifier.gd")
	var launched: Array = []
	var focused := [false]
	var enabled := [true]
	DesktopNotifier.focus_override = func() -> bool: return focused[0]
	DesktopNotifier.launch_override = func(program: String, args: PackedStringArray) -> void: launched.append([program, args])
	var tabs := SessionTabs.new()
	tabs.notify_outside_enabled = func() -> bool: return enabled[0]
	var model := SessionModel.new()
	tabs.add_session("s1", Control.new(), model, "Session 1")
	model.finish_turn("end_turn")
	assert_eq(launched.size(), 1, "el turno terminado avisa")
	if launched.size() == 1:
		assert_eq(launched[0][0], "notify-send" if OS.get_name() == "Linux" else launched[0][0], "notify-send en Linux")
		assert_true(" ".join(launched[0][1]).contains("Session 1"), "nombra la sesión · %s" % [launched[0][1]])
	model.finish_turn("cancelled")
	assert_eq(launched.size(), 1, "un turno cancelado no avisa")
	var first := PermissionRequest.new()
	model.add_permission(first)
	model.add_permission(PermissionRequest.new())
	assert_eq(launched.size(), 2, "una espera avisa una vez")
	model.cancel_pending_permissions()
	focused[0] = true
	model.add_permission(PermissionRequest.new())
	model.finish_turn("end_turn")
	assert_eq(launched.size(), 2, "con el editor enfocado, nada")
	model.cancel_pending_permissions()
	focused[0] = false
	enabled[0] = false
	model.finish_turn("end_turn")
	assert_eq(launched.size(), 2, "con el ajuste apagado, nada")
	assert_eq(DesktopNotifier.command_for("Windows", "a", "b"), [], "Windows: solo la atención de la ventana")
	var mac := DesktopNotifier.command_for("macOS", "T", "say \"hi\"")
	assert_eq(mac[2], "display notification \"say \\\"hi\\\"\" with title \"T\"", "osascript con comillas escapadas")
	DesktopNotifier.focus_override = Callable()
	DesktopNotifier.launch_override = Callable()
	tabs.free()


## m11-91, m21-03: punto azul en la que terminó un turno sin ser la activa, hasta que la mirás; el botón de la fila
## cuenta las que te esperan y lleva a la próxima, primero las que esperan un permiso.
func test_attention() -> void:
	var tabs := SessionTabs.new()
	var models: Array[SessionModel] = [SessionModel.new(), SessionModel.new(), SessionModel.new()]
	for i in 3:
		tabs.add_session("s%d" % (i + 1), Control.new(), models[i], "Session %d" % (i + 1))
	tabs.select("s1")
	var bar: TabBar = tabs.get(&"_bar")
	var button: Button = tabs.get(&"_attention_button")
	assert_false(button.visible, "nada te espera")
	models[0].turn_finished.emit("end_turn")
	assert_eq(bar.get_tab_title(0), "Session 1", "la activa no queda sin mirar")
	models[2].turn_finished.emit("end_turn")
	assert_true(bar.get_tab_icon(2) != null and bar.get_tab_title(2) == "Session 3", "terminó sin mirarla: punto, sin glifo · " + bar.get_tab_title(2))
	assert_true(bar.get_tab_icon(2).get_image().get_pixel(bar.get_tab_icon(2).get_width() / 2, bar.get_tab_icon(2).get_height() / 2).is_equal_approx(SessionTabs.UNREAD_COLOR), "azul")
	assert_true(button.visible and button.text == "1" and button.icon != null and button.tooltip_text.contains("Session 3"), "el botón la cuenta · %s" % button.text)
	models[1].add_permission(PermissionRequest.new())
	assert_true(button.text == "⚠ 1" and button.tooltip_text.contains("Waiting for you: Session 2"), "un permiso pesa más · %s" % button.text)
	button.pressed.emit()
	assert_eq(tabs.active_id(), "s2", "va primero a la que espera un permiso")
	models[1].cancel_pending_permissions()
	button.pressed.emit()
	assert_eq(tabs.active_id(), "s3", "después a la del turno sin mirar")
	assert_true(bar.get_tab_title(2) == "Session 3" and bar.get_tab_icon(2) == null, "mirarla saca la marca")
	assert_false(button.visible, "ya no queda nada")
	models[1].turn_finished.emit("cancelled")
	assert_false(button.visible, "un turno cancelado no cuenta")
	tabs.free()


func test_next_attention() -> void:
	var ids := PackedStringArray(["a", "b", "c", "d"])
	assert_eq(SessionTabs.next_attention(ids, "c", {}, {"b": true, "d": true}), "d", "la siguiente, dando la vuelta")
	assert_eq(SessionTabs.next_attention(ids, "c", {"a": true}, {"d": true}), "a", "las que esperan primero")
	assert_eq(SessionTabs.next_attention(ids, "a", {"a": true}, {}), "", "la activa no cuenta")
