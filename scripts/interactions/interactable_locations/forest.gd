extends QuestObjective

const Preparation := preload("res://scripts/quests/expedition_preparation.gd")

enum ForestState {
	HEALTHY,
	DEPLETED
}

@onready var trees: Node3D = $trees;
@onready var stumps: Node3D = $stumps;
@onready var danger_marker: Node3D = get_node_or_null("danger_marker") as Node3D

@export var regrow_time: float = 100.0
@export var quest_time: float = 5.0

var _quest_running: bool = false;
var salvaged_remnants := false
var _pending_reward: Dictionary[ItemInfo, int] = {}
var _pending_behaviour := ""
var _pending_outcome: QuestOutcome
var _pending_reveal_occupation := false
var _regrow_version: int = 0
var _regrow_timer: SceneTreeTimer

func _ready() -> void:
	super();
	var states: Array[String] = []
	for state_name in ForestState.keys():
		states.append(state_name)
	state_machine = StateMachine.new(states)
	_set_forest_state(ForestState.HEALTHY)
	_initialize_occupation.call_deferred()

func interact() -> void:
	pass;

func can_interact() -> bool:
	return has_visible_quest_activity() or (not _quest_running and not get_filtered_quest_types().is_empty());

func get_filtered_quest_types(active_state: int = state_machine.get_current_state_index()) -> Array[String]:
	var options := super.get_filtered_quest_types(active_state)
	if salvaged_remnants: options.erase("recover_timber")
	if not options.has(Preparation.FIELD_TRIAL) or not is_instance_valid(Manager.instance):
		return options
	if Manager.instance.hub.alchemy_trial_completed or Manager.instance.quests.get_commissions().any(
		func(quest: Quest) -> bool: return quest.quest_key == Preparation.FIELD_TRIAL
	):
		options.erase(Preparation.FIELD_TRIAL)
	return options

func get_quest_profile_reward_preview(quest_type_key: String) -> Array[RewardPreview]:
	if quest_type_key != Preparation.FIELD_TRIAL:
		return super.get_quest_profile_reward_preview(quest_type_key)
	return [
		RewardPreview.new(Preparation.SALVE, 1, 1),
		RewardPreview.new(Preparation.DRAUGHT, 1, 1),
	]

func _set_tree_state(tree_enabled: bool) -> void:
	trees.visible = tree_enabled;
	stumps.visible = not tree_enabled;
	toggle_collision(not tree_enabled);

func _set_forest_state(state: ForestState) -> void:
	if state == ForestState.HEALTHY: salvaged_remnants = false
	state_machine.set_state(ForestState.keys()[state])
	_set_tree_state(state == ForestState.HEALTHY)
	Manager.instance.quests.quest_availability_changed.emit()

func execute_quest(q: Quest) -> void:
	if _quest_running:
		return;
	_quest_running = true;
	_pending_reward.clear()
	_pending_behaviour = ""
	_pending_outcome = null
	_pending_reveal_occupation = false

	var behaviour := get_quest_behaviour(q.quest_key, "harvest")
	var duration := get_effective_quest_duration(q, quest_time)
	var occupation := get_occupation()
	if behaviour == "secure" and occupation != null:
		duration = occupation.get_security_duration(duration)
	if not await q.wait_for_work(duration, get_tree()):
		_quest_running = false
		return
	if q.quest_key == Preparation.FIELD_TRIAL:
		q.return_from_quest()
		_quest_running = false
		return

	_pending_behaviour = behaviour
	_pending_reveal_occupation = not is_occupation_revealed()
	var danger_multiplier := 1.0 if has_occupation() else 0.0
	var outcome := roll_quest_outcome(q, danger_multiplier)
	_pending_outcome = outcome
	if outcome != null:
		_pending_reward = outcome.roll_loot()
		_append_monster_report(outcome)
	else:
		var lootable := hex.structure.structure_info as LootableStructureInfo
		if lootable != null and behaviour in ["forage", "harvest"]:
			_pending_reward = lootable.roll_loot()
	q.return_from_quest();
	_quest_running = false;

func _start_regrow(remaining: float = -1.0) -> void:
	_regrow_version += 1
	var current_regrow_version := _regrow_version
	_regrow_timer = get_tree().create_timer(regrow_time if remaining < 0.0 else remaining, false)
	_regrow_timer.timeout.connect(func() -> void:
		if current_regrow_version == _regrow_version and state_machine.get_current_state() == "DEPLETED":
			_set_forest_state(ForestState.HEALTHY)
	)
	
func complete_quest(_q: Quest) -> void:
	if _q.quest_key == Preparation.FIELD_TRIAL:
		_complete_alchemy_trial(_q)
		return
	if _q.quest_key == "recover_timber": salvaged_remnants = true
	if _pending_reveal_occupation:
		reveal_occupation()
	if _pending_outcome != null:
		if _pending_behaviour == "secure":
			if not _pending_outcome.is_dangerous:
				clear_occupation()
		elif _pending_outcome.has_next_state():
			_set_forest_state(ForestState[_pending_outcome.next_state] as ForestState)
		_pending_outcome.complete_journal_task()
	else:
		match _pending_behaviour:
			"forage", "replant":
				_set_forest_state(ForestState.HEALTHY)
			"secure":
				clear_occupation()
			_:
				_set_forest_state(ForestState.DEPLETED)
	if state_machine.get_current_state() == "DEPLETED":
		_start_regrow()
	_update_danger_marker()
	grant_player_inventory_rewards(_pending_reward, _q)
	_pending_reward.clear()
	_pending_behaviour = ""
	_pending_outcome = null
	_pending_reveal_occupation = false

func _complete_alchemy_trial(quest: Quest) -> void:
	var hub := Manager.instance.hub
	if hub.alchemy_trial_completed:
		return
	hub.alchemy_trial_completed = true
	var samples: Dictionary[ItemInfo, int] = {
		Preparation.SALVE: 1,
		Preparation.DRAUGHT: 1,
	}
	var deposited := hub.deposit_items(samples)
	if not deposited.is_empty():
		quest.context["stockpile_reward_received"] = true
		Manager.instance.toast.notify_rewards(tr("QUEST_NOTICE_ADDED_TO_STOCKPILE") % quest.get_display_name(), deposited)

func _initialize_occupation() -> void:
	if hex == null:
		return
	var grid := hex.region_instance.hex_grid if hex.region_instance != null else null
	var rng := grid.create_rng("forest_occupation:%s" % hex.cube_id) if grid != null else null
	ensure_occupation_selected(rng, false)
	_update_danger_marker()

func _update_danger_marker() -> void:
	if danger_marker != null:
		danger_marker.visible = has_occupation() and is_occupation_revealed()

func _append_monster_report(outcome: QuestOutcome) -> void:
	if outcome == null or not _pending_reveal_occupation or not has_occupation():
		return
	var occupation := get_occupation()
	if occupation == null:
		return
	outcome.append_summary(tr("QUEST_REPORT_MONSTER_SPOTTED") % [
		occupation.get_display_name(),
		AdventurerRank.get_display_name(occupation.get_difficulty()),
	])
