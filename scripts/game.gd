extends Node
## Autoload: roster, settings and save data.

var patients: Array = []
var gross := 0
var data := {"stars": {}, "best": {}, "money": 0, "day": 1, "gross": 0, "upgrades": {}, "ratings": []}

const UPGRADES := [
	{"id": "suction", "name": "Turbo Suction", "desc": "Sucks up wax 40% faster per level.", "costs": [150, 400]},
	{"id": "lamp", "name": "LED Scope Light", "desc": "Brighter light and a wider view.", "costs": [120, 300]},
	{"id": "gel", "name": "Numbing Gel", "desc": "Patients feel 20% less pain per level.", "costs": [200, 500]},
	{"id": "warm", "name": "Warm Irrigator", "desc": "Softens wax faster. No cold shock.", "costs": [150, 350]},
	{"id": "clock", "name": "Longer Appointments", "desc": "+15 seconds per patient per level.", "costs": [180, 420]},
]

func _ready() -> void:
	patients = JSON.parse_string(FileAccess.get_file_as_string("res://data/patients.json"))
	if FileAccess.file_exists("user://save.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
		if d is Dictionary:
			data.merge(d, true)
	gross = int(data.get("gross", 0))

func save() -> void:
	data.gross = gross
	var f := FileAccess.open("user://save.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(data))

func patient(id: String) -> Dictionary:
	for p in patients:
		if p.id == id:
			return p
	return {}

func up(id: String) -> int:
	return int((data.upgrades as Dictionary).get(id, 0))

func buy(id: String) -> bool:
	for u in UPGRADES:
		if u.id == id:
			var lv := up(id)
			if lv >= u.costs.size() or int(data.money) < int(u.costs[lv]):
				return false
			data.money = int(data.money) - int(u.costs[lv])
			data.upgrades[id] = lv + 1
			save()
			return true
	return false

func add_rating(r: int) -> void:
	var a: Array = data.ratings
	a.append(r)
	while a.size() > 20:
		a.pop_front()
	save()

func rating() -> float:
	var a: Array = data.ratings
	if a.is_empty():
		return 0.0
	var t := 0.0
	for r in a:
		t += float(r)
	return t / a.size()
