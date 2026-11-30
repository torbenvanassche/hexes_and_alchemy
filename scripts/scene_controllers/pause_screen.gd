class_name PauseMenu extends Panel

@export var resume_button: Button;
@export var settings_button: Button;
@export var quit_button: Button;

@onready var checkpoint_name: LineEdit = %CheckpointName
@onready var checkpoints: OptionButton = %Checkpoints
@onready var save_button: Button = %SaveCheckpoint
@onready var load_button: Button = %LoadCheckpoint
@onready var feedback: Label = %SaveFeedback
@onready var _checkpoint_scroll: ScrollContainer = %CheckpointsScroll
var _history: SaveHistoryControls
var _slots: Array[Dictionary] = []
var _development_slots: Array[Dictionary] = []
var _exit_pending := false

func _ready() -> void:
	_build_save_controls()
	checkpoint_name.text = tr("PAUSE_DEFAULT_CHECKPOINT_NAME")
	checkpoint_name.placeholder_text = tr("PAUSE_CHECKPOINT_NAME")
	get_viewport().size_changed.connect(_fit_dialog)
	_fit_dialog()
	resume_button.pressed.connect(Manager.instance.pause_game.bind(false))
	
	settings_button.pressed.connect(_on_settings)
	quit_button.pressed.connect(_confirm_quit)
	%SaveAndQuit.pressed.connect(_save_and_quit)
	var confirm_quit: ConfirmationDialog = %ConfirmQuit
	confirm_quit.title = tr("SAVE_QUIT_DISCARD")
	confirm_quit.dialog_text = tr("SAVE_QUIT_CONFIRM")
	confirm_quit.ok_button_text = tr("SAVE_QUIT_DISCARD")
	confirm_quit.cancel_button_text = tr("SETTINGS_BACK")
	confirm_quit.confirmed.connect(_on_quit)
	SaveGames.slots_changed.connect(_update_last_saved)
	save_button.pressed.connect(_save_checkpoint)
	load_button.pressed.connect(_load_checkpoint)
	checkpoints.item_selected.connect(_select_checkpoint)
	%OpenCheckpoints.pressed.connect(show_checkpoints)
	%BackFromCheckpoints.pressed.connect(_show_main_page)
	%DevelopmentCheckpoints.item_selected.connect(_select_development_checkpoint)
	%LoadDevelopment.pressed.connect(_load_development_checkpoint)
	visibility_changed.connect(_on_visibility_changed)
	_show_main_page()
	_refresh_checkpoints()

func _on_visibility_changed() -> void:
	if visible: _show_main_page()

func _show_main_page() -> void:
	var returning := _checkpoint_scroll.visible
	_update_last_saved()
	%QuitFeedback.hide()
	%Actions.show()
	_checkpoint_scroll.hide()
	%CheckpointsFooter.hide()
	%Title.text = "SCENE_PAUSE_MENU_NAME"
	if returning and is_visible_in_tree() and InputManager.is_device(InputManager.InputDevice.CONTROLLER):
		%OpenCheckpoints.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cancel") and _checkpoint_scroll.visible and SceneManager.get_front_ui() == self:
		get_viewport().set_input_as_handled()
		_show_main_page()

func show_checkpoints() -> void:
	_refresh_checkpoints()
	%Actions.hide()
	_checkpoint_scroll.show()
	%CheckpointsFooter.show()
	%Title.text = "PAUSE_CHECKPOINTS"
	%BackFromCheckpoints.grab_focus()

func _refresh_checkpoints() -> void:
	_slots = SaveGames.list_slots()
	checkpoints.clear()
	for slot in _slots:
		var label: String = tr("TITLE_SAVE_DAMAGED") if slot.damaged else slot.label
		checkpoints.add_item(tr("TITLE_SAVE_ENTRY") % [label, int(slot.day), str(slot.saved_at).replace("T", " ")])
	load_button.disabled = _slots.is_empty()
	checkpoints.disabled = _slots.is_empty()
	if _slots.is_empty(): checkpoints.add_item(tr("PAUSE_NO_CHECKPOINTS"))
	_set_feedback(SaveGames.save_block_reason())
	save_button.disabled = not feedback.text.is_empty()
	_development_slots = SaveGames.list_development_checkpoints()
	%DevelopmentSection.visible = not _development_slots.is_empty()
	%DevelopmentCheckpoints.clear()
	for slot in _development_slots: %DevelopmentCheckpoints.add_item(slot.label)
	_select_development_checkpoint(0)
	_select_checkpoint(0)

func _select_development_checkpoint(index: int) -> void:
	if index >= 0 and index < _development_slots.size():
		%DevelopmentDescription.text = _development_slots[index].description

func _load_development_checkpoint() -> void:
	var index: int = %DevelopmentCheckpoints.selected
	if index < 0 or index >= _development_slots.size(): return
	if not SaveGames.load_development_checkpoint(_development_slots[index].id): _set_feedback(SaveGames.last_error)

func _select_checkpoint(index: int) -> void:
	if index >= 0 and index < _slots.size():
		checkpoints.tooltip_text = checkpoints.get_item_text(index)
		load_button.disabled = _slots[index].damaged
		checkpoint_name.text = _slots[index].label if _slots[index].kind == "manual" else ""
		_history.select_slot(_slots[index].slot, bool(_slots[index].backup))
	else:
		checkpoints.tooltip_text = ""
		_history.select_slot("", false)

func _save_checkpoint() -> void:
	if SaveGames.save_slot(checkpoint_name.text):
		_refresh_checkpoints()
		_set_feedback(tr("PAUSE_CHECKPOINT_SAVED"))
	else:
		_set_feedback(SaveGames.last_error)

func _load_checkpoint() -> void:
	var index := checkpoints.selected
	if index < 0 or index >= _slots.size(): return
	if not SaveGames.load_slot(_slots[index].slot): _set_feedback(SaveGames.last_error)
	
func _on_settings() -> void:
	SceneManager.set_visible_by_name("pause_menu", false);
	SceneManager.add(DataManager.instance.get_scene_by_name("settings_menu"))
	
func _on_quit() -> void:
	get_tree().quit()

func _confirm_quit() -> void:
	%ConfirmQuit.popup_centered()

func _save_and_quit() -> void:
	if _exit_pending: return
	var active := SceneManager.get_active_scene()
	var grid := active.node as MainGrid if active != null else null
	if is_instance_valid(grid) and grid.is_streaming_busy():
		_exit_pending = true
		%SaveAndQuit.disabled = true
		%QuitFeedback.text = tr("SAVE_QUIT_WAITING")
		%QuitFeedback.show()
		await grid.finish_pending_streaming_for_save()
		_exit_pending = false
		%SaveAndQuit.disabled = false
		if not %Actions.is_visible_in_tree(): return
	if SaveGames.save_exit_checkpoint():
		_on_quit()
		return
	%QuitFeedback.text = SaveGames.last_error
	%QuitFeedback.show()

func _update_last_saved() -> void:
	var timestamp := SaveGames.last_saved_at
	%LastSaved.text = tr("SAVE_LAST_NONE") if timestamp.is_empty() else tr("SAVE_LAST_AT") % timestamp.replace("T", " ")

func _build_save_controls() -> void:
	_history = SaveHistoryControls.new()
	%CheckpointsPage.add_child(_history)
	%CheckpointsPage.move_child(_history, checkpoint_name.get_parent().get_index() + 1)
	_history.feedback.connect(_set_feedback)

func _set_feedback(message: String) -> void:
	feedback.text = message
	feedback.visible = not message.is_empty()

func _fit_dialog() -> void:
	var viewport_size := get_viewport_rect().size
	$CenterContainer/MenuPanel.custom_minimum_size.x = minf(420.0, maxf(1.0, viewport_size.x - 40.0))
	_checkpoint_scroll.custom_minimum_size.y = minf(410.0, maxf(1.0, viewport_size.y - 160.0))
