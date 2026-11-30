extends Node

## Owns click placement independently of the inventory window. Stock is consumed
## by PlaceableStructureInfo only after a valid placement succeeds.
var structure: PlaceableStructureInfo
var inventory: ContentGroup
var source_slot: ContentSlotResource
var hovered_hex: HexBase
var rotation_y := NAN
var preview := StructurePlacementPreview.new()
var hidden_windows: Array[Control] = []
var _player: PlayerController
var _placement_panel: PanelContainer
var _plot_hint: Label
var _hint: Label
var _controller_aim: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SaveGames.load_started.connect(func() -> void: finish(false))
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	var screen := Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(screen)
	_controller_aim = Label.new()
	screen.add_child(_controller_aim)
	_controller_aim.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_controller_aim.offset_left = -12
	_controller_aim.offset_right = 12
	_controller_aim.offset_top = -16
	_controller_aim.offset_bottom = 16
	_controller_aim.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_controller_aim.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_controller_aim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_controller_aim.theme_type_variation = &"SectionTitle"
	_controller_aim.text = "+"
	_controller_aim.hide()
	_placement_panel = PanelContainer.new()
	screen.add_child(_placement_panel)
	_placement_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_placement_panel.offset_top = -16
	_placement_panel.offset_bottom = -16
	_placement_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_placement_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_placement_panel.theme_type_variation = &"ControllerHints"
	_placement_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_placement_panel.minimum_size_changed.connect(_placement_panel.reset_size)
	var hint_content := VBoxContainer.new()
	hint_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_placement_panel.add_child(hint_content)
	_plot_hint = Label.new()
	_plot_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_content.add_child(_plot_hint)
	_hint = Label.new()
	hint_content.add_child(_hint)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.theme_type_variation = &"CompactLabel"
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.text = tr("PLACEMENT_HINT")
	_placement_panel.hide()

func begin(info: PlaceableStructureInfo, stockpile: ContentGroup, slot: ContentSlotResource = null) -> bool:
	finish()
	if info == null or stockpile == null or not stockpile.has_all(info.build_cost) or not is_instance_valid(Manager.instance.player_instance): return false
	structure = info
	inventory = stockpile
	source_slot = slot
	_player = Manager.instance.player_instance
	for window: Node in get_tree().root.find_children("*", "Control", true, false):
		if window is DraggableControl and window.is_visible_in_tree():
			hidden_windows.append(window)
			window.hide()
	PlaceableContentSlotUI.is_placing_placeable = true
	_placement_panel.show()
	return true

func finish(restore_windows := true) -> void:
	preview.clear()
	structure = null
	inventory = null
	source_slot = null
	hovered_hex = null
	rotation_y = NAN
	PlaceableContentSlotUI.is_placing_placeable = false
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	for window: Control in hidden_windows:
		if restore_windows and is_instance_valid(window): window.show()
	hidden_windows.clear()
	if is_instance_valid(_placement_panel): _placement_panel.hide()

func _process(_delta: float) -> void:
	_controller_aim.visible = is_instance_valid(Manager.instance) and not get_tree().paused and InputManager.is_device(InputManager.InputDevice.CONTROLLER) and not Manager.instance.controller_ui_active() and (structure != null or not Manager.instance.move_player)
	if structure == null: return
	if not is_instance_valid(_player) or SaveGames.is_loading:
		finish(false)
		return
	if source_slot != null and (source_slot.count <= 0 or not structure.uses_content(source_slot.get_content())):
		finish()
		return
	_update_hover(_player.interactor_component.peek_hex_from_mouse())
	var valid := structure.can_place_on(hovered_hex, inventory, rotation_y)
	preview.update(structure, hovered_hex, valid, rotation_y)
	Input.set_default_cursor_shape(Input.CURSOR_CAN_DROP if valid else Input.CURSOR_FORBIDDEN)
	var using_controller := InputManager.is_device(InputManager.InputDevice.CONTROLLER)
	_hint.visible = not using_controller
	_hint.text = tr("PLACEMENT_HINT_BINDINGS") % [InputManager.action_label("primary_action"), InputManager.action_label("cancel"), InputManager.action_label("camera_rotate_left"), InputManager.action_label("camera_rotate_right")]
	_plot_hint.visible = structure.id == "forge"
	_plot_hint.text = "PLACEMENT_FORGE_VALID_PLOT" if valid else "PLACEMENT_FORGE_CHOOSE_PLOT"
	_placement_panel.visible = _plot_hint.visible or _hint.visible
	var bottom_margin := 64.0 if using_controller else 16.0
	_placement_panel.position.y = get_viewport().get_visible_rect().end.y - _placement_panel.size.y - bottom_margin

func _update_hover(next: HexBase) -> void:
	if next != hovered_hex:
		hovered_hex = next
		rotation_y = structure.get_placement_rotation_y(hovered_hex) if hovered_hex != null else NAN

func _input(event: InputEvent) -> void:
	if structure == null: return
	if event.is_action_pressed("inventory") or event.is_action_pressed("journal"):
		get_viewport().set_input_as_handled()
		finish()
		return
	if event.is_action_pressed("cancel") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		get_viewport().set_input_as_handled()
		finish()
	elif event.is_action_pressed("primary_action"):
		get_viewport().set_input_as_handled()
		if not is_instance_valid(_player):
			return
		var interactor := _player.interactor_component
		var target: HexBase
		if event is InputEventMouseButton:
			target = interactor.peek_hex_at_screen_position(event.position)
		elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
			target = interactor.peek_hex_at_screen_position(get_viewport().get_visible_rect().get_center())
		else:
			target = interactor.peek_hex_from_mouse()
		try_place_at(target)
	elif event.is_action_pressed("camera_rotate_left") or event.is_action_pressed("camera_rotate_right"):
		if not is_nan(rotation_y): rotation_y += PI / 3.0 * (1.0 if event.is_action_pressed("camera_rotate_left") else -1.0)
		get_viewport().set_input_as_handled()

func try_place_at(hex: HexBase) -> bool:
	if structure == null: return false
	_update_hover(hex)
	if not structure.place_on(hex, inventory, rotation_y): return false
	finish()
	return true
