class_name ZuvaTongue
extends RefCounted
## The visitors' language and the translator that slowly learns it.
##
## A spoken line is a list of pieces [zuva, turkish, level]: the piece is
## understood once the translator (GameState.word_level) reaches `level`.
## Missing pieces show as "…", so the same sentence grows whole over the game.
## Every word always means the same thing: WORDS is the player's word book.

const GAP := "…"
## word -> [meaning, level at which the word book shows it]
const WORDS := {
	"zuva": ["ev", 2], "ba": ["bizim", 2], "tolu": ["taş", 1], "zerru": ["zerre, toz", 1], "timu": ["vermek", 1], "vire": ["almak", 1],
	"nema": ["değer", 1], "zib": ["yol", 1], "zub": ["duvar", 2], "zab": ["söz", 1], "nu": ["değil, yok", 1], "iya": ["evet", 1],
	"su": ["sen", 1], "mi": ["ben", 1], "ora": ["onlar", 2], "zubi": ["kırmak", 2], "dela": ["dinlemek", 2], "lumi": ["anı", 3],
	"luma": ["ışık", 2], "sela": ["su", 2], "neva": ["çocuk", 3], "teru": ["toprak", 3], "halu": ["kapı", 3], "numa": ["ad", 3],
	"vela": ["gelmek", 2], "fera": ["gitmek", 2], "vasa": ["beklemek", 2], "tavu": ["teşekkür", 2], "zali": ["güzel", 1], "mora": ["acı", 3],
	"ziri": ["küçük", 1], "uru": ["büyük, çok", 1], "oru": ["gök", 3], "una": ["bir", 1], "duva": ["iki", 1], "tera": ["üç", 1],
}


## The line as it is spoken.
static func spoken(line: Array) -> String:
	return " ".join(line.map(func(p: Array) -> String: return String(p[0]))).strip_edges()


## The line as the translator gives it at `level`.
static func heard(line: Array, level: int) -> String:
	var out: Array[String] = []
	for p in line:
		var known := level >= int(p[2])
		var t: String = p[1]
		if known:
			if t != "":
				out.append(t)
		elif out.is_empty() or not out[-1].begins_with(GAP):
			out.append(GAP)
		# a gap keeps the sentence's closing mark
		if not known and t != "" and t[-1] in [".", "?", "!"]:
			out[-1] = GAP + t[-1] if t[-1] != "." else GAP
	return " ".join(out)


## Share of the pieces understood, 0 .. 1.
static func clarity(line: Array, level: int) -> float:
	var n := 0
	for p in line:
		if level >= int(p[2]):
			n += 1
	return float(n) / maxi(1, line.size())


static func known_words(level: int) -> Array:
	return WORDS.keys().filter(func(w: String) -> bool: return level >= int(WORDS[w][1]))
