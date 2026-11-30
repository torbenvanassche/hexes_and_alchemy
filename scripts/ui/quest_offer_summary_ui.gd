class_name QuestOfferSummaryUI extends HBoxContainer

const READY_COLOR := &"StatusSuccessLabel"
const WAITING_COLOR := &"StatusWarningLabel"

func set_offer(offer: QuestOfferPreview, crew_role: String) -> void:
	%CrewValue.text = crew_role
	%CrewNote.text = tr("QUEST_OFFER_READY_COUNT") % offer.ready_count if offer.has_crew else tr("QUEST_OFFER_WAITING")
	if offer.minimum_crew_offer >= 0:
		%CrewNote.text = tr("OFFER_CREW_MINIMUM") % offer.minimum_crew_offer
	%CrewNote.theme_type_variation = READY_COLOR if offer.has_crew else WAITING_COLOR
	%Crew.tooltip_text = offer.get_crew_tooltip()

	var has_timing := offer.timing != null
	%TripValue.text = tr("QUEST_OFFER_ABOUT_TIME") % _format_time(offer.timing.get_return_seconds()) if has_timing else "—"
	if offer.route_unavailable:
		%TripNote.text = tr("QUEST_OFFER_NO_ROUTE")
	elif has_timing:
		%TripNote.text = tr("QUEST_OFFER_READY_AGAIN") % _format_time(offer.timing.get_available_again_seconds())
	else:
		%TripNote.text = ""

	%Trip.tooltip_text = ""
	if has_timing:
		var timing := offer.timing
		%Trip.tooltip_text = tr("OFFER_TIMING") % [
			ceili(timing.travel_seconds), ceili(timing.work_seconds), ceili(timing.travel_seconds),
			ceili(timing.rest_seconds), timing.get_available_again_seconds(),
		]
		%Trip.tooltip_text += "\n" + tr("OFFER_ESTIMATE_HINT")
	elif offer.route_unavailable:
		%Trip.tooltip_text = tr("SHIPMENT_NO_ROUTE")

	%IncomeValue.text = str(offer.service_income)
	%Income.tooltip_text = tr("OFFER_BUDGET") % [offer.wages, offer.supplies_value, offer.service_income]

func _format_time(seconds: int) -> String:
	if seconds < 60:
		return tr("QUEST_DETAIL_DURATION") % seconds
	return tr("QUEST_OFFER_MINUTES_SECONDS") % [floori(seconds / 60.0), seconds % 60]
