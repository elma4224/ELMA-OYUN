extends RefCounted
## The owner's rules for the words in the game, as far as a test can see them:
## no grand words, no ready-made phrases, no long dashes, no emoji, few exclamation marks.

const FOLDERS := ["res://scripts/game", "res://scripts/ui", "res://scripts/station"]
const GRAND := ["eşsiz", "büyüleyici", "muhteşem", "kadim", "gizemli", "sonsuz boşluk", "evrenin", "tebrikler", "hazır mısın", "macera", "aynı zamanda", "olağanüstü", "efsanevi", "ne yazık ki", "bulunmamaktadır"]


## [file, line, text] of every quoted string outside comments.
static func strings() -> Array:
	var out := []
	var quoted := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	for folder: String in FOLDERS:
		for f in DirAccess.get_files_at(folder):
			if not f.ends_with(".gd"):
				continue
			var lines := FileAccess.get_file_as_string(folder + "/" + f).split("\n")
			for i in lines.size():
				if not lines[i].strip_edges().begins_with("#"):
					for m in quoted.search_all(lines[i]):
						out.append([f, i + 1, m.get_string(1)])
	return out


func test_the_words_are_plain() -> bool:
	var ok := true
	var seen := 0
	var emoji := RegEx.create_from_string("[\\x{1F300}-\\x{1FAFF}\\x{2600}-\\x{27BF}]")
	for s: Array in strings():
		var t: String = s[2]
		seen += 1
		var low := t.to_lower()
		for g: String in GRAND:
			if low.contains(g):
				print("%s:%d says “%s”: %s" % [s[0], s[1], g, t])
				ok = false
		if (t.contains("—") or t.contains("–")) and t.length() > 2:
			print("%s:%d has a long dash: %s" % [s[0], s[1], t])
			ok = false
		if t.count("!") > 1 or emoji.search(t) != null:
			print("%s:%d shouts: %s" % [s[0], s[1], t])
			ok = false
	return ok and seen > 1500
