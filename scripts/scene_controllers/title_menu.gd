extends Panel

var _slots: Array[Dictionary] = []
var _history: SaveHistoryControls

@onready var _continue_button: Button = %Continue
@onready var _new_game_button: Button = %NewGame
@onready var _load_game_button: Button = %LoadGame
@onready var _save_slots: OptionButton = %SaveSlots
@onready var _diorama_viewport: SubViewport = %Diorama.get_node("Viewport")

func _ready() -> void:
	WorldLoading.dismiss()
	_history = SaveHistoryControls.new()
	_history.show_preferences = false
	%SaveHistory.add_child(_history)
	_history.feedback.connect(_show_feedback)
	_continue_button.pressed.connect(_continue_game)
	_new_game_button.pressed.connect(_start_new_game)
	_load_game_button.pressed.connect(_show_load_game)
	%Settings.pressed.connect(_show_settings)
	%Quit.pressed.connect(func() -> void: get_tree().quit())
	%LoadSelected.pressed.connect(_load_selected)
	%Back.pressed.connect(_show_main)
	_save_slots.item_selected.connect(_on_slot_selected)
	_diorama_viewport.size_changed.connect(_redraw_diorama)
	get_viewport().size_changed.connect(_fit_menu)
	_fit_menu()
	_refresh_slots()
	(_new_game_button if _continue_button.disabled else _continue_button).grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("cancel") and not event.is_action_pressed("ui_cancel"): return
	if SceneManager.get_front_ui() != self:
		SceneManager.remove_current_ui_scene()
	elif %LoadActions.visible:
		_show_main()
	else:
		return
	get_viewport().set_input_as_handled()

func _refresh_slots() -> void:
	_slots = SaveGames.list_slots()
	var latest := SaveGames.latest_player_save(_slots)
	_continue_button.disabled = latest.is_empty()
	_continue_button.visible = not latest.is_empty()
	_new_game_button.theme_type_variation = &"PrimaryButton" if latest.is_empty() else &"Button"
	_load_game_button.disabled = _slots.is_empty()
	%LatestSave.visible = not latest.is_empty()
	if latest.is_empty(): return
	%LatestSave.text = tr("SAVE_LAST_AT") % str(latest.saved_at).replace("T", " ")

func _start_new_game() -> void:
	if not SaveGames.start_new_game(): _show_feedback(SaveGames.last_error)

func _continue_game() -> void:
	if not SaveGames.load_latest_player_save(SaveGames.list_slots()):
		var message := SaveGames.last_error
		_refresh_slots()
		_show_feedback(message)

func _show_load_game() -> void:
	_show_feedback("")
	%MainActions.hide()
	%LoadActions.show()
	_save_slots.clear()
	for entry: Dictionary in _slots:
		var label: String = entry.label if not entry.damaged else tr("TITLE_SAVE_DAMAGED")
		_save_slots.add_item(tr("TITLE_SAVE_ENTRY") % [label, int(entry.day), str(entry.saved_at).replace("T", " ")])
	_save_slots.select(0)
	_on_slot_selected(0)
	_save_slots.grab_focus()

func _on_slot_selected(index: int) -> void:
	if index < 0 or index >= _slots.size(): return
	var entry := _slots[index]
	_save_slots.tooltip_text = _save_slots.get_item_text(index)
	%LoadSelected.disabled = entry.damaged
	_history.select_slot(entry.slot, entry.backup)
	_show_feedback("")

func _load_selected() -> void:
	var index := _save_slots.selected
	if index < 0 or index >= _slots.size(): return
	if not SaveGames.load_slot(_slots[index].slot): _show_feedback(SaveGames.last_error)

func _show_main() -> void:
	%LoadActions.hide()
	%MainActions.show()
	_show_feedback("")
	_load_game_button.grab_focus()

func _show_settings() -> void:
	var settings := SceneManager.add(DataManager.instance.get_scene_by_name("settings_menu"))
	if settings == null: return
	var menu := settings.node as Control
	%Content.hide()
	menu.hidden.connect(_on_settings_closed, CONNECT_ONE_SHOT)

func _on_settings_closed() -> void:
	%Content.show()
	%Settings.grab_focus()

func _show_feedback(message: String) -> void:
	%Feedback.text = message
	%Feedback.visible = not message.is_empty()

func _fit_menu() -> void:
	var width := get_viewport_rect().size.x
	var show_diorama := width >= 760.0
	%Diorama.visible = show_diorama
	%MenuColumn.custom_minimum_size.x = clampf(width * 0.34, 360.0, 460.0) if show_diorama else 0.0
	%Content.custom_minimum_size.x = minf(320.0, maxf(1.0, width - 40.0))

func _redraw_diorama() -> void:
	_diorama_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
