extends Node
## Global game state: story, missions and progress.

signal mission_changed(text)
signal story(text)
signal objective_progress(text)

var missions := [
	{"title": "משימה 1: נחיתה", "story": "2031. מבצע 'סופת חול'. היחידה שלך נחתה ליד בסיס אויב נטוש. חסל את הסיירים בשטח.", "type": "kill", "count": 5},
	{"title": "משימה 2: מודיעין", "story": "בסיס האויב מחזיק מסמכים על מתקפה מתוכננת. אסוף 3 תיקי מודיעין.", "type": "collect", "count": 3},
	{"title": "משימה 3: המפקד", "story": "המפקד של שכירי החרב יצא מהבונקר. חסל אותו ואת שומריו וחלץ את עצמך.", "type": "boss", "count": 1},
]
var current := 0
var progress := 0

func start_mission(i: int) -> void:
	current = i
	progress = 0
	var m = missions[i]
	story.emit(m.story)
	mission_changed.emit(m.title)
	_emit_progress()

func add_progress(kind: String) -> bool:
	var m = missions[current]
	if m.type != kind:
		return false
	progress += 1
	_emit_progress()
	return progress >= m.count

func _emit_progress() -> void:
	var m = missions[current]
	var label := {"kill": "חוסלו", "collect": "נאספו", "boss": "מפקד"}[m.type]
	objective_progress.emit("%s: %d/%d" % [label, progress, m.count])
