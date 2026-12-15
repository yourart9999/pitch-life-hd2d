extends Node
## Global typed event bus for cross-scene communication (Call Down, Signal Up).

signal day_changed(season: int, week: int, day: int)
signal time_slot_changed(slot_index: int, slot_name: String)
signal stats_updated
signal money_changed(personal_cash: int, club_cash: int)
signal relation_changed(npc_id: String, delta: int)
signal club_changed(club_id: String, city_id: String)
signal match_requested(match_context: Dictionary)
signal match_completed(result: Dictionary)
signal dilemma_triggered(dilemma: Dictionary)
signal toast_message(text: String, kind: String)
signal edition_changed(edition_name: String)
signal graphics_changed(quality_level: int)
signal career_ended(summary: Dictionary)
signal role_changed(new_role: String)
signal proposals_updated
signal facility_upgraded(facility_key: String, new_level: int)
signal contract_updated(npc_id: String, accepted: bool)
signal save_slots_updated
