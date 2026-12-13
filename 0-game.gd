extends Node
## Global game state: story, missions and progress.

signal mission_changed(text)
signal story(title, text)
signal objective_progress(text)

var missions := [
	{"title": "משימה 1: נחיתה", "story": "2031. מבצע 'סופת חול'. היחידה שלך נחתה מול עיירה שנכבשה על ידי שכירי חרב. חסל את 6 הסיירים שמסתובבים ליד הכביש.", "hint": "עקוב אחרי החץ הצהוב. אויבים הם הנקודות האדומות במפה.", "type": "kill", "count": 6},
	{"title": "משימה 2: מודיעין", "story": "בבתים של העיירה מוסתרים מסמכים על מתקפה מתוכננת. אסוף 3 תיקי מודיעין כחולים.", "hint": "התיקים מסומנים בעמוד אור כחול ובנקודות כחולות במפה. היזהר משומרים.", "type": "collect", "count": 3},
	{"title": "משימה 3: המפקד", "story": "המפקד של שכירי החרב יצא מהבונקר בקצה הצפוני של הבסיס. חסל אותו ואת שומריו.", "hint": "המפקד מסומן בנקודה כתומה. הוא חזק במיוחד, תשתמש במחסות.", "type": "boss", "count": 1},
]
var current := 0
var progress := 0
var map_rects: Array = []

func start_mission(i: int) -> void:
	current = i
	progress = 0
	var m: Dictionary = missions[i]
	mission_changed.emit(m["title"])
	_emit_progress()
	story.emit(m["title"], str(m["story"]) + "\n\n" + str(m["hint"]))

func add_progress(kind: String) -> bool:
	var m: Dictionary = missions[current]
	if m["type"] != kind:
		return false
	progress += 1
	_emit_progress()
	return progress >= int(m["count"])

func _emit_progress() -> void:
	var m: Dictionary = missions[current]
	var labels := {"kill": "אויבים שחוסלו", "collect": "תיקי מודיעין", "boss": "המפקד"}
	var label: String = labels[m["type"]]
	objective_progress.emit("%s: %d/%d" % [label, progress, int(m["count"])])
