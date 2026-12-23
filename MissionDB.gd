extends RefCounted
## Data-driven mission definitions. Add new entries to MISSIONS + ORDER to extend the game.

const ORDER := ["m1", "m2", "m3", "m4", "m5"]

const MISSIONS := {
	"m1": {
		"playable": true, "location": "loc_village",
		"title_key": "m1_title", "desc_key": "m1_desc", "objective_key": "m1_objective", "tip_key": "m1_tip",
		"type": "tutorial",
		"steps": ["move", "jump", "ride", "smash"],
		"rewards": {"key": "reward_m1"},
		"spawn": {"player": Vector2(260, 0), "horse": Vector2(520, 0), "foes": []},
		"thresholds": {"x": [300, 520, 1200, 0]},
	},
	"m2": {
		"playable": true, "location": "loc_temple",
		"title_key": "m2_title", "desc_key": "m2_desc", "objective_key": "m2_objective", "tip_key": "m2_tip",
		"type": "hunt",
		"foes": [1500.0, 1900.0, 2300.0, 2700.0],
		"rewards": {"key": "reward_m2"},
		"spawn": {"player": Vector2(900, 0), "horse": Vector2(1180, 0)},
	},
	"m3": {
		"playable": true, "location": "loc_bridge",
		"title_key": "m3_title", "desc_key": "m3_desc", "objective_key": "m3_objective", "tip_key": "m3_tip",
		"type": "ride",
		"target_distance": 900.0,
		"rewards": {"key": "reward_m3"},
		"spawn": {"player": Vector2(1100, 0), "horse": Vector2(1200, 0)},
	},
	"m4": {
		"playable": false, "location": "loc_castle",
		"title_key": "m4_title", "desc_key": "m4_desc", "objective_key": "m4_objective", "tip_key": "m4_tip",
		"type": "locked", "rewards": {"key": "reward_soon"},
	},
	"m5": {
		"playable": false, "location": "loc_shrine",
		"title_key": "m5_title", "desc_key": "m5_desc", "objective_key": "m5_objective", "tip_key": "m5_tip",
		"type": "locked", "rewards": {"key": "reward_soon"},
	},
}

const LOCATION_NODES := {
	"loc_village": {"map_pos": Vector2(0.208, 0.377), "mission": "m1"},
	"loc_temple": {"map_pos": Vector2(0.508, 0.396), "mission": "m2"},
	"loc_bamboo": {"map_pos": Vector2(0.436, 0.776), "mission": "m2"},
	"loc_bridge": {"map_pos": Vector2(0.817, 0.773), "mission": "m3"},
	"loc_castle": {"map_pos": Vector2(0.580, 0.598), "mission": "m4"},
	"loc_shrine": {"map_pos": Vector2(0.86, 0.41), "mission": "m5"},
}
