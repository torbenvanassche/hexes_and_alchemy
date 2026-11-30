extends RefCounted

const SALVE := preload("res://resources/item_info/restorative_salve.tres")
const DRAUGHT := preload("res://resources/item_info/surveyors_draught.tres")
const FIELD_TRIAL := "alchemy_field_trial"
const SALVE_REST_MULTIPLIER := 0.65
const DRAUGHT_SURVEY_BONUS := 1

static func for_quest(quest_key: String) -> ItemInfo:
	if quest_key.is_empty() or quest_key == FIELD_TRIAL:
		return null
	return DRAUGHT if quest_key == "scout" else SALVE
