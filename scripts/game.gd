extends Control

const DAILY_EXPENSE = 35

var player = {
	"money": 2400,
	"stress": 10,
	"reputation": 50,
	"days": 1,
	"flags": []
}

var events = []
var seen_events = []
var current_event = null
var ending_mode = false

@onready var money_label = $StatsBar/MoneyLabel
@onready var stress_label = $StatsBar/StressLabel
@onready var days_label = $StatsBar/DaysLabel
@onready var choice1 = $ChoicesContainer/Choice1
@onready var choice2 = $ChoicesContainer/Choice2
@onready var choice3 = $ChoicesContainer/Choice3

var card_title: Label
var card_body: Label
var portrait: TextureRect

func _ready():
	card_title = find_child("CardTitle")
	card_body = find_child("CardBody")
	portrait = find_child("Portrait")
	load_events()
	connect_buttons()
	show_intro()

func show_intro():
	var intro = get_event_by_id("fired")
	if intro:
		seen_events.append("fired")
		current_event = intro
		display_event(intro)
	update_stats_display()

func load_events():
	var file = FileAccess.open("res://data/events.json", FileAccess.READ)
	if file == null:
		print("ERROR: Could not open events.json")
		return
	var json = JSON.new()
	var err = json.parse(file.get_as_text())
	file.close()
	if err == OK:
		events = json.get_data()
	else:
		print("ERROR: Failed to parse events.json")

func get_event_by_id(id):
	for event in events:
		if event["id"] == id:
			return event
	return null

func connect_buttons():
	choice1.pressed.connect(_on_choice_pressed.bind(0))
	choice2.pressed.connect(_on_choice_pressed.bind(1))
	choice3.pressed.connect(_on_choice_pressed.bind(2))

func next_turn():
	player["days"] += 1
	player["money"] -= DAILY_EXPENSE
	update_stats_display()

	if check_endings():
		return

	if player["money"] <= 0:
		end_game("You've run out of money. Without rent, without food, without options — you lose the apartment. The street is colder than you expected.")
		return

	if player["stress"] >= 100:
		end_game("The pressure became unbearable. You couldn't sleep, couldn't think straight. One morning you simply couldn't get up. The breakdown was total and quiet.")
		return

	var eligible = get_eligible_events()
	if eligible.is_empty():
		show_default_card()
		return

	current_event = eligible[randi() % eligible.size()]
	seen_events.append(current_event["id"])
	display_event(current_event)

func get_eligible_events():
	var eligible = []
	for event in events:
		if event.get("is_ending", false):
			continue
		if event["id"] in seen_events:
			continue
		if check_conditions(event.get("conditions", {})):
			eligible.append(event)
	return eligible

func check_conditions(conditions):
	for key in conditions:
		var value = conditions[key]
		match key:
			"money_lte":
				if player["money"] > value:
					return false
			"money_gte":
				if player["money"] < value:
					return false
			"stress_gte":
				if player["stress"] < value:
					return false
			"days_gte":
				if player["days"] < value:
					return false
			"days_lte":
				if player["days"] > value:
					return false
			"flags_has":
				if not value in player["flags"]:
					return false
			"flags_not":
				if value in player["flags"]:
					return false
	return true

func set_portrait(character: String):
	if portrait == null:
		return
	if character == "":
		portrait.visible = false
		return
	var texture = load("res://assets/" + character + ".jpg")
	if texture:
		portrait.texture = texture
		portrait.visible = true
	else:
		portrait.visible = false

func display_event(event):
	card_title.text = event["title"]
	card_body.text = event["body"]
	set_portrait(event.get("character", ""))

	var is_ending = event.get("is_ending", false)
	ending_mode = is_ending

	if is_ending:
		choice1.text = "Play Again"
		choice1.visible = true
		choice2.visible = false
		choice3.visible = false
		return

	var choices = event.get("choices", [])
	var buttons = [choice1, choice2, choice3]

	for i in range(3):
		if i < choices.size():
			buttons[i].text = choices[i]["text"]
			buttons[i].visible = true
		else:
			buttons[i].visible = false

func _on_choice_pressed(index):
	if ending_mode:
		restart_game()
		return

	if current_event == null:
		next_turn()
		return

	var choices = current_event.get("choices", [])
	if index >= choices.size():
		return

	apply_effects(choices[index].get("effects", {}))
	next_turn()

func apply_effects(effects):
	for key in effects:
		var value = effects[key]
		match key:
			"money":
				player["money"] += value
			"stress":
				player["stress"] = clamp(player["stress"] + value, 0, 100)
			"reputation":
				player["reputation"] = clamp(player["reputation"] + value, 0, 100)
			"flags_add":
				if not value in player["flags"]:
					player["flags"].append(value)
			"flags_remove":
				player["flags"].erase(value)

func update_stats_display():
	money_label.text = "$ " + str(int(player["money"]))
	stress_label.text = "Stress  " + str(int(player["stress"])) + " / 100"
	days_label.text = "Day  " + str(player["days"])

func check_endings():
	if "got_job" in player["flags"] and player["days"] >= 35:
		if "left_crime" in player["flags"]:
			return trigger_ending("ending_redemption")
		else:
			return trigger_ending("ending_recovery")
	if "became_informant" in player["flags"]:
		return trigger_ending("ending_informant")
	if "went_deeper" in player["flags"] and "police_aware" in player["flags"] and player["days"] >= 32:
		return trigger_ending("ending_arrested")
	if "went_deeper" in player["flags"] and player["days"] >= 44 and not "police_aware" in player["flags"]:
		return trigger_ending("ending_crime_boss")
	return false

func trigger_ending(ending_id):
	if ending_id in seen_events:
		return false
	var ending = get_event_by_id(ending_id)
	if ending:
		seen_events.append(ending_id)
		current_event = ending
		display_event(ending)
		return true
	return false

func end_game(message):
	ending_mode = true
	card_title.text = "Game Over"
	card_body.text = message
	choice1.text = "Play Again"
	choice1.visible = true
	choice2.visible = false
	choice3.visible = false
	current_event = null

func show_default_card():
	ending_mode = false
	card_title.text = "Another Day"
	card_body.text = "Nothing significant happens. The money keeps draining. $" + str(DAILY_EXPENSE) + " a day for food, utilities, existence. You check your phone. No messages."
	choice1.text = "Keep going..."
	choice1.visible = true
	choice2.visible = false
	choice3.visible = false
	current_event = {"id": "_default", "choices": [{"text": "Keep going...", "effects": {"stress": 3}}]}

func restart_game():
	ending_mode = false
	player = {
		"money": 2400,
		"stress": 10,
		"reputation": 50,
		"days": 1,
		"flags": []
	}
	seen_events = []
	current_event = null
	show_intro()
