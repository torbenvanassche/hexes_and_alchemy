class_name QuestPostingService extends RefCounted

const Preparation := preload("res://scripts/quests/expedition_preparation.gd")

class PostResult extends RefCounted:
	var success := false
	var quest: Quest
	var message_key := ""

signal quest_posted(quest: Quest)
signal posting_failed(message_key: String, quest: Quest)

var quest_manager: QuestManager
var hub: HubState
var player: PlayerController

func _init(
	_manager: QuestManager = null,
	_hub: HubState = null,
	_player: PlayerController = null
) -> void:
	quest_manager = _manager
	hub = _hub
	player = _player

func post_quest(
	location: HexBase,
	quest_type_key: String,
	reward_amount: int,
	minimum_rank_override: int,
	rank_experience_reward: int,
	selected_support_ids: Array[String],
	supply_inventory: ContentGroup,
	extra_context: Dictionary[String, Variant] = {},
	preparation: ItemInfo = null
) -> PostResult:
	var result := PostResult.new()
	if quest_manager == null:
		return _fail(result, "QUEST_POST_FAILED")

	var quest := Quest.new(
		location,
		quest_type_key,
		reward_amount,
		minimum_rank_override,
		rank_experience_reward
	)
	quest.set_selected_support_ids(selected_support_ids)
	quest.context.merge(extra_context, true)
	result.quest = quest

	if quest_type_key == "scout" and not quest_manager.is_valid_scout_location(location):
		return _fail(result, "QUEST_POST_LOCATION_UNAVAILABLE")
	var posting_error := quest_manager.get_posting_error(quest)
	if posting_error != "":
		return _fail(result, posting_error)
	if not _reserve_reward(quest):
		return _fail(result, "QUEST_POST_NOT_ENOUGH_CURRENCY")

	if quest.requires_objective():
		var objective := quest.get_objective()
		if objective == null or not objective.assign_required_supplies(quest, supply_inventory):
			quest_manager.refund_quest_reward(quest)
			return _fail(result, "QUEST_POST_MISSING_SUPPLIES")
		quest.context["supplies_reserved"] = true
		quest.context["supply_source"] = supply_inventory

	if preparation != null:
		var supply: Dictionary[ItemInfo, int] = {preparation: 1}
		if preparation != Preparation.for_quest(quest_type_key) or hub == null or not hub.withdraw_items(supply):
			quest_manager.release_quest_supplies(quest)
			quest_manager.refund_quest_reward(quest)
			return _fail(result, "ALCHEMY_PREP_MISSING")
		quest.context["preparation"] = preparation
		quest.context["preparation_reserved"] = true

	if not quest_manager.add_quest(quest):
		quest.release_preparation(hub)
		quest_manager.release_quest_supplies(quest)
		quest_manager.refund_quest_reward(quest)
		return _fail(result, "QUEST_POST_FAILED")

	result.success = true
	quest_posted.emit(quest)
	return result

func _fail(result: PostResult, message_key: String) -> PostResult:
	result.message_key = message_key
	posting_failed.emit(message_key, result.quest)
	return result

func _reserve_reward(quest: Quest) -> bool:
	var amount := quest.get_offered_currency_reward()
	if amount <= 0:
		return true
	if hub != null:
		if not hub.reserve_currency(amount):
			return false
		quest.context["reward_source"] = hub
	elif player != null and player.currency >= amount:
		player.currency -= amount
		quest.context["reward_source"] = player
	else:
		return false
	quest.context["reward_reserved"] = true
	return true
