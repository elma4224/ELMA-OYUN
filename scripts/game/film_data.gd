class_name FilmData
extends RefCounted
## The short films in between (GuestFilm): the first time somebody stands on the
## hill, and what the player sees outside before a guest of the story comes in.
## A film is a list of shots:
##   time    seconds
##   cam     [from, to]: where the camera stands at the start and at the end
##   aim     [from, to]: what it looks at; the name of a visitor: their face
##   fov     its angle, one number or [from, to]
##   me      [at, toward]: the player's own figure ("" takes it away)
##   work    so many turns of the bolt: the shot waits until the player has done them
##   folk    who -> {at, toward | walk: [points], wait: seconds until they set off,
##           acts: [[second, gesture]], gaze, hold, sit}; who is not named goes on
##   do      [[second, what, ...]]: stone, sound, puff, blink (GuestFilm._do)
##   say     [[from, to, words]]
## A Vector3 is (x, metres above the ground there, z), a Vector4 a place in the
## ship's own space, a Vector2 a spot on the ground.

const FOOT := Vector2(9.7, 10.3)                # before the lowest step of the stair
const HILL := Vector2(-20.0, 44.0)              # the crater's rim behind the ship
const LEG := Vector2(-7.79, 2.91)               # beside the ship's loose foot: the sun falls there
const AT_BOLT := Vector2(-7.62, 3.02)           # where one stands to reach its bolt
const BOLT_AT := Vector2(-7.40, 3.45)           # what they turn to there
## The bolt's head on the thin brace of that foot (the ship's space), and its
## own axes: x level, y up, z out of the brace, to the camera.
const BOLT := Transform3D(Vector3(-0.457, 0.0, 0.889), Vector3(0.360, 0.914, 0.185), Vector3(-0.813, 0.405, -0.418), Vector3(-7.620, -4.636, 3.469))

const FILMS := {
	# --- somebody is there: nothing else happens
	"ayak": [
		{"time": 4.4, "cam": [Vector3(-18.5, 1.7, 11.5), Vector3(-17.2, 1.6, 10.6)], "aim": [Vector3(-7.9, 1.7, 3.2), Vector3(-8.2, 1.6, 3.3)], "fov": 42.0,
			"me": [AT_BOLT, BOLT_AT], "folk": {"zib": {"at": HILL, "toward": LEG}},
			"say": [[0.8, 4.0, "Ayağın cıvatası gevşemiş. Yürürken sallanan buymuş."]]},
		{"time": 0.9, "work": 3, "cam": [Vector3(-9.75, 1.65, 2.75), Vector3(-9.5, 1.6, 2.85)], "aim": [Vector3(-7.6, 1.06, 3.3), Vector3(-7.6, 1.06, 3.3)], "fov": 40.0},
		{"time": 3.0, "cam": [Vector3(-9.2, 1.62, 5.7), Vector3(-9.15, 1.62, 5.5)], "aim": [Vector3(-7.85, 1.56, 2.95), Vector3(-7.85, 1.58, 2.95)], "fov": 34.0,
			"me": [LEG, HILL], "say": [[0.5, 2.9, "Gözümün ucunda bir şey kıpırdadı."]]},
		{"time": 4.6, "cam": [Vector3(-9.6, 1.9, 6.6), Vector3(-9.6, 1.9, 6.6)], "aim": [Vector3(-20.0, 1.2, 44.0), Vector3(-20.0, 1.3, 44.0)], "fov": [13.0, 9.0], "me": "",
			"say": [[0.7, 4.4, "Tepede biri durmuş, bana bakıyordu."]]},
		{"time": 4.4, "cam": [Vector3(-16.6, 1.3, 39.6), Vector3(-16.9, 1.35, 40.0)], "aim": [Vector3(-20.0, 1.45, 44.0), Vector3(-20.0, 1.5, 44.0)], "fov": 33.0,
			"folk": {"zib": {"at": HILL, "toward": LEG, "acts": [[0.5, "look"]]}}},
		{"time": 6.6, "cam": [Vector3(-7.5, 1.6, -0.6), Vector3(-7.55, 1.62, -0.4)], "aim": [Vector3(-16.8, 0.9, 50.0), Vector3(-16.6, 0.9, 50.0)], "fov": 23.0,
			"me": [LEG, HILL], "folk": {"zib": {"at": Vector2(-18.2, 47.0), "walk": [Vector2(-16.2, 51.5), Vector2(-13.0, 59.0)]}},
			"say": [[0.8, 5.2, "Seslenecek oldum, arkasını dönüp gitti."]]},
	],
	# --- before a guest comes in
	"kapida": [
		{"time": 5.0, "cam": [Vector3(2.5, 1.3, 20.5), Vector3(3.3, 1.25, 19.2)], "aim": [Vector3(11.0, 1.9, 11.5), Vector3(10.0, 1.7, 10.8)], "fov": 40.0,
			"folk": {"zib": {"at": Vector2(13.4, 14.6), "walk": [FOOT]}},
			"say": [[0.7, 4.6, "Tepedeki geri geldi. Bu kez geminin dibine kadar sokuldu."]]},
		{"time": 5.4, "cam": [Vector3(6.6, 1.0, 13.2), Vector3(6.9, 0.95, 12.9)], "aim": [Vector3(9.4, 0.85, 10.0), Vector3(9.4, 0.65, 9.9)], "fov": 42.0,
			"folk": {"zib": {"at": FOOT, "toward": Vector2(8.9, 9.6), "gaze": Vector3(9.0, 0.1, 9.7), "acts": [[0.4, "wrap"]]}},
			"do": [[1.2, "stone", Vector2(9.05, 9.25), 0.085, "standart_gri"], [2.3, "stone", Vector2(9.05, 9.62), 0.075, "kumtasi_kehribar"], [3.4, "stone", Vector2(9.05, 9.98), 0.08, "arduvaz_mavi"]],
			"say": [[0.9, 5.0, "Merdivenin dibine üç taş dizdi."]]},
		{"time": 4.0, "cam": [Vector4(0.9, 1.75, 10.12, 1), Vector4(1.2, 1.65, 10.12, 1)], "aim": ["zib", "zib"], "fov": 27.0,
			"folk": {"zib": {"at": FOOT, "toward": Vector2(2.0, 9.6), "gaze": Vector4(1.0, 1.4, 9.4, 1)}},
			"say": [[0.5, 3.7, "Sonra başını kaldırıp kapıya baktı."]]},
	],
	"usta": [
		{"time": 5.0, "cam": [Vector3(-4.4, 1.0, 19.6), Vector3(-3.9, 1.0, 18.9)], "aim": [Vector3(0.6, 1.8, 11.4), Vector3(0.9, 1.7, 11.0)], "fov": 42.0,
			"folk": {"zub": {"at": Vector2(-1.6, 14.4), "walk": [Vector2(0.4, 12.4), Vector2(1.35, 11.35)]}},
			"say": [[0.7, 4.7, "İri yarı biri geminin altında dolaşıyordu."]]},
		{"time": 4.4, "cam": [Vector3(-1.9, 1.25, 13.6), Vector3(-1.7, 1.25, 13.4)], "aim": [Vector3(1.3, 1.35, 10.9), Vector3(1.3, 1.35, 10.9)], "fov": 40.0,
			"folk": {"zub": {"at": Vector2(1.38, 11.15), "toward": Vector2(1.38, 10.0), "gaze": Vector3(1.38, 1.6, 10.2), "acts": [[0.8, "point"], [2.3, "point"]]}},
			"do": [[1.4, "sound", "knock"]], "say": [[0.6, 4.0, "Merdivenin demirine üç kere vurdu."]]},
		{"time": 4.4, "cam": [Vector3(3.6, 1.35, 13.2), Vector3(3.4, 1.35, 13.0)], "aim": ["zub", "zub"], "fov": 32.0,
			"folk": {"zub": {"at": Vector2(1.38, 11.15), "toward": Vector2(1.38, 10.0), "gaze": Vector3(1.0, 1.4, 10.3), "acts": [[0.2, "listen"]]}},
			"say": [[0.5, 4.0, "Kulağını dayayıp dinledi."]]},
	],
	"dinle": [
		{"time": 4.6, "cam": [Vector3(5.6, 0.75, 16.4), Vector3(5.9, 0.75, 15.9)], "aim": [Vector3(10.6, 1.5, 11.2), Vector3(9.9, 1.4, 10.6)], "fov": 42.0,
			"folk": {"zab": {"at": Vector2(12.7, 13.2), "walk": [FOOT], "hold": "bundle"}},
			"say": [[0.6, 4.3, "Bu seferki küçücüktü. Kucağında bir bez vardı."]]},
		{"time": 5.6, "cam": [Vector4(3.6, 0.7, 15.0, 1), Vector4(2.9, 1.0, 14.6, 1)], "aim": ["zab", "zab"], "fov": 36.0,
			"folk": {"zab": {"at": Vector4(8.3, -5.35, 9.6, 1), "walk": [Vector4(3.9, -1.93, 9.6, 1)]}},
			"say": [[0.5, 5.2, "Merdiveni tek başına çıktı."]]},
		{"time": 4.2, "cam": [Vector4(-3.4, 1.7, 13.6, 1), Vector4(-3.2, 1.6, 13.3, 1)], "aim": ["zab", "zab"], "fov": 30.0,
			"folk": {"zab": {"at": Vector4(0.35, 0.0, 9.75, 1), "toward": Vector4(0.0, 0.0, 8.4, 1), "gaze": Vector4(0.2, 0.7, 9.0, 1), "acts": [[0.3, "listen"]]}},
			"say": [[0.4, 3.9, "Kapıyı çalmadan önce bezi biraz dinledi."]]},
	],
	"cumle": [
		{"time": 4.8, "cam": [Vector3(-14.8, 0.9, 36.4), Vector3(-15.1, 0.95, 36.9)], "aim": [Vector3(-19.2, 1.5, 44.0), Vector3(-19.2, 1.5, 44.0)], "fov": 38.0,
			"folk": {"zib": {"at": HILL, "toward": Vector2(0, 8)}, "zab": {"at": Vector2(-18.5, 44.2), "toward": Vector2(0, 8), "hold": "lantern"}},
			"do": [[1.0, "blink", "lantern"], [1.9, "blink", "lantern"], [2.8, "blink", "lantern"]], "say": [[0.6, 4.4, "Tepede bir ışık üç kere yanıp söndü."]]},
		{"time": 4.4, "cam": [Vector3(-14.5, 2.6, 36.0), Vector3(-14.2, 2.6, 35.4)], "aim": [Vector4(0.0, 0.6, 9.0, 1), Vector4(0.0, 0.6, 9.0, 1)], "fov": 30.0,
			"do": [[0.9, "blink", "door"], [1.8, "blink", "door"], [2.7, "blink", "door"]], "say": [[0.4, 4.0, "Ben de kapının lambasını üç kere yaktım."]]},
		{"time": 4.8, "cam": [Vector3(-5.6, 1.0, 22.6), Vector3(-5.3, 1.0, 22.2)], "aim": [Vector3(-9.6, 1.4, 27.8), Vector3(-8.8, 1.4, 27.0)], "fov": 42.0,
			"folk": {"zib": {"at": Vector2(-11.4, 28.6), "walk": [Vector2(-7.8, 24.6)]}, "zab": {"at": Vector2(-10.0, 28.9), "walk": [Vector2(-6.6, 24.9)], "hold": "lantern"}},
			"say": [[0.5, 4.4, "Bu kez iki kişi geliyorlardı."]]},
	],
	"kapilar": [
		{"time": 4.8, "cam": [Vector3(5.8, 0.95, 15.6), Vector3(6.1, 0.95, 15.2)], "aim": [Vector3(11.0, 1.7, 11.6), Vector3(10.4, 1.5, 11.0)], "fov": 40.0,
			"folk": {"zub": {"at": Vector2(12.8, 13.5), "walk": [Vector2(10.3, 10.7)], "hold": "slab"}},
			"say": [[0.6, 4.4, "Ubzum kucağında yassı bir taşla geldi."]]},
		{"time": 5.6, "cam": [Vector3(6.7, 1.0, 13.3), Vector3(7.0, 0.95, 13.0)], "aim": [Vector3(9.9, 0.9, 10.2), Vector3(9.7, 0.7, 10.0)], "fov": 42.0,
			"folk": {"zub": {"at": Vector2(10.25, 10.6), "toward": Vector2(9.0, 9.6), "gaze": Vector3(9.2, 0.1, 9.7), "sit": true, "acts": [[1.7, "nod"]]}},
			"do": [[1.5, "lay", "zub", Vector2(9.35, 9.62)], [1.5, "sound", "pebble"], [1.55, "puff", Vector2(9.35, 9.62)]],
			"say": [[0.6, 5.2, "Merdivenin altına yerleştirip eliyle bastırdı."]]},
		{"time": 4.0, "cam": [Vector3(7.7, 0.42, 12.9), Vector3(7.85, 0.42, 12.7)], "aim": [Vector3(9.75, 0.95, 10.2), Vector3(9.75, 0.98, 10.2)], "fov": 44.0,
			"folk": {"zub": {"at": Vector2(10.25, 10.6), "toward": Vector2(9.0, 9.6), "gaze": Vector3(8.4, 0.6, 9.6)}},
			"say": [[0.4, 3.7, "O merdivenin sallandığını ben bile fark etmemiştim."]]},
	],
	"cocuk": [
		{"time": 4.8, "cam": [Vector3(6.4, 1.1, 17.6), Vector3(6.8, 1.1, 17.0)], "aim": [Vector3(11.0, 0.9, 12.4), Vector3(11.0, 0.8, 12.3)], "fov": 40.0,
			"folk": {"zab": {"at": Vector2(11.3, 13.3), "toward": Vector2(11.3, 12.0), "gaze": Vector3(11.2, 0.0, 12.2), "sit": true}},
			"do": [[0.0, "rows", 9]], "say": [[0.6, 4.5, "Zaleya kapıyı çalmadı, merdivenin önüne çöktü."]]},
		{"time": 6.6, "cam": [Vector3(11.2, 3.5, 10.9), Vector3(11.2, 3.9, 10.7)], "aim": [Vector3(11.2, 0.0, 12.65), Vector3(11.2, 0.0, 12.65)], "fov": 46.0,
			"folk": {"zab": {"at": Vector2(11.3, 13.3), "toward": Vector2(11.3, 12.0), "gaze": Vector3(11.2, 0.0, 12.2), "sit": true, "acts": [[0.2, "wrap"], [4.0, "wrap"]]}},
			"do": [[0.4, "rows", 10], [0.9, "rows", 11], [1.4, "rows", 12], [1.9, "rows", 13], [2.4, "rows", 14], [2.9, "rows", 15], [3.4, "rows", 16], [3.9, "rows", 17], [4.4, "rows", 18], [4.9, "rows", 19]],
			"say": [[0.4, 3.2, "Yere küçük taşlar diziyordu."], [3.6, 6.3, "Camdan saydım, on dokuz tane."]]},
	],
	"sofra": [
		{"time": 5.4, "cam": [Vector3(-2.2, 1.0, 20.2), Vector3(-2.0, 1.0, 19.9)], "aim": [Vector3(-4.6, 1.4, 26.6), Vector3(-4.0, 1.4, 25.6)], "fov": 46.0,
			"folk": {"zub": {"at": Vector2(-5.0, 27.6), "walk": [Vector2(-3.6, 23.0)], "hold": "bread"}, "zib": {"at": Vector2(-6.6, 28.2), "walk": [Vector2(-5.0, 23.0)]},
				"zab": {"at": Vector2(-3.7, 27.2), "walk": [Vector2(-2.6, 23.0)], "hold": "lantern"}},
			"do": [[0.0, "light", "lantern"]], "say": [[0.5, 5.0, "Üçü birden geliyordu."]]},
		{"time": 5.4, "cam": [Vector3(-7.2, 1.5, 31.2), Vector3(-6.9, 1.5, 30.6)], "aim": [Vector3(-2.2, 2.6, 14.0), Vector3(-2.0, 2.6, 14.0)], "fov": 42.0,
			"folk": {"zub": {"at": Vector2(-4.7, 26.6), "walk": [Vector2(-3.0, 21.4)]}, "zib": {"at": Vector2(-6.2, 27.0), "walk": [Vector2(-4.4, 21.6)]}, "zab": {"at": Vector2(-3.5, 26.0), "walk": [Vector2(-2.0, 21.2)]}},
			"do": [[0.0, "light", "lantern"], [0.0, "light", "door"]], "say": [[0.4, 5.0, "Ubzum ekmeği düşürmemek için ağır ağır yürüyordu."]]},
	],
	"sokaklar": [
		{"time": 5.0, "cam": [Vector3(4.4, 1.0, -12.8), Vector3(4.2, 1.1, -13.2)], "aim": [Vector3(2.6, 3.4, -24.0), Vector3(2.4, 3.8, -24.0)], "fov": 50.0,
			"folk": {"zib": {"at": Vector2(4.6, -17.4), "toward": Vector2(2.0, -40.0), "gaze": Vector4(-6.0, 22.0, -60.0, 1)}},
			"say": [[0.6, 4.6, "Ziravi kapıyı çalmadan önce durup göğe baktı."]]},
		{"time": 5.2, "cam": [Vector3(2.4, 1.3, -20.4), Vector3(2.5, 1.35, -20.2)], "aim": ["zib", "zib"], "fov": 36.0,
			"folk": {"zib": {"at": Vector2(4.6, -17.4), "toward": Vector2(2.0, -40.0), "gaze": Vector4(-6.0, 22.0, -60.0, 1), "acts": [[0.5, "point"], [2.3, "point"]]}},
			"say": [[0.4, 4.8, "Eliyle havada bir yol çizdi, sonra vazgeçti."]]},
	],
	"makine": [
		{"time": 5.2, "cam": [Vector3(1.9, 1.1, -17.4), Vector3(1.6, 1.1, -16.9)], "aim": [Vector4(-0.7, -2.1, -6.0, 1), Vector4(-0.7, -2.0, -6.0, 1)], "fov": 55.0,
			"folk": {"zub": {"at": Vector2(-0.9, -12.8), "toward": Vector2(-0.9, -5.0), "gaze": Vector4(-0.6, 1.4, -5.6, 1)}},
			"do": [[0.0, "light", "laser"]], "say": [[0.5, 4.8, "Lazer çalıştıkça pencerede kırmızı bir ışık yanıp sönüyordu."]]},
		{"time": 4.8, "cam": [Vector3(-3.3, 1.2, -9.7), Vector3(-3.1, 1.2, -9.9)], "aim": ["zub", "zub"], "fov": 36.0,
			"folk": {"zub": {"at": Vector2(-0.9, -12.8), "toward": Vector2(-0.9, -5.0), "gaze": Vector4(-0.6, 1.4, -5.6, 1), "acts": [[1.4, "look"]]}},
			"do": [[0.0, "light", "laser"]], "say": [[0.4, 4.4, "Ubzum yaklaşmadı, uzaktan seyretti."]]},
	],
	"kapi": [
		{"time": 4.8, "cam": [Vector4(1.0, 1.75, 10.12, 1), Vector4(1.25, 1.68, 10.12, 1)], "aim": [Vector3(11.2, 1.1, 11.7), Vector3(11.2, 1.1, 11.7)], "fov": 32.0,
			"folk": {"zib": {"at": Vector2(10.7, 10.9), "toward": Vector2(3.0, 9.6), "gaze": Vector4(1.0, 1.4, 9.4, 1)}, "zub": {"at": Vector2(12.1, 11.8), "toward": Vector2(3.0, 9.6), "gaze": Vector4(1.0, 1.4, 9.4, 1)},
				"zab": {"at": Vector2(10.4, 12.3), "toward": Vector2(3.0, 9.6), "gaze": Vector4(1.0, 1.4, 9.4, 1)}},
			"say": [[0.5, 4.4, "Üçü de merdivenin dibinde bekliyordu."]]},
		{"time": 6.4, "cam": [Vector3(14.6, 1.6, 17.4), Vector3(16.6, 4.4, 20.4)], "aim": [Vector3(8.6, 1.5, 9.8), Vector3(4.6, 4.0, 8.4)], "fov": 48.0,
			"do": [[0.0, "light", "door"]], "say": [[0.5, 4.8, "Bu kez kapıyı çalan olmadı."]]},
	],
}


## What the player does in a shot that waits: key, words.
const WORK := ["Sol tık", "Basılı tut, cıvatayı sık"]


static func has(id: String) -> bool:
	return FILMS.has(id)


## Seconds a film takes when nobody skips it and the bolt is turned at once.
static func length(id: String) -> float:
	var sum := 0.0
	for s: Dictionary in FILMS[id]:
		sum += float(s["time"]) + float(s.get("work", 0)) * GuestFilm.TURN
	return sum
