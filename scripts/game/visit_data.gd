class_name VisitData
extends RefCounted
## What happens when a visitor docks. Story scenes are played once, in the order
## the story asks for them; between them the three come by for small talk.
##
## A step of a scene is one of
##   {"note": text}                      something seen, no words
##   {"who": "zib", "say": [[zuva, turkish, level], ...], "act": name}
##   {"choice": [{"text", "trust", "say", "hand"}, ...]}   the player answers;
##                                       "hand" is their own gesture (PlayerHands): wave, give, both
##   {"give": {...}} / {"take": "memory"}          things change hands
## `act` is the visitor's gesture: look, count, wrap, nod, listen, sit, point.
## A scene may name its place ("stage": door, bench, window, table) and what the
## visitors carry in ("hold": bundle, stone, hammer).

const PEOPLE := {
	"zib": {"name": "Ziravi", "folk": "Zib", "trade": "yolcu, tüccar", "colour": Color("9a7fc4")},
	"zub": {"name": "Ubzum", "folk": "Zub", "trade": "taş ustası", "colour": Color("8570ab")},
	"zab": {"name": "Zaleya", "folk": "Zab", "trade": "söz bekçisi", "colour": Color("b195d6")},
}

const SCENES := {
	# --- chapter 2
	"kapida": {"who": ["zib"], "steps": [
		{"note": "Kapı açıldı. Eşikte biri durdu, içeri girmeden önce uzun uzun baktı."},
		{"who": "zib", "act": "look", "say": [["Zib zab.", "Selam.", 1]]},
		{"who": "zib", "act": "count", "say": [["Una.", "Bir.", 1], ["Duva.", "İki.", 1], ["Tera.", "Üç.", 1]]},
		{"note": "Taşları sayıyor. Uğuldayana gelince sustu."},
		{"choice": [
			{"text": "Merhaba. Hoş geldin.", "trust": 1, "hand": "wave", "say": [["…", "…", 0]]},
			{"text": "Bu taşın nesi var?", "trust": 0, "say": [["Dela.", "Dinle.", 2]]},
			{"text": "(Elini taştan çek, bekle.)", "trust": 2, "say": [["Iya.", "Evet.", 1]]}]},
		{"who": "zib", "act": "wrap", "say": [["Zuva ba", "Evimizi mi", 3], ["zubiri?", "kırıyorsun?", 2]]},
		{"take": "memory"},
		{"note": "Uğuldayan taşı beze sardı. Yerine bir avuç zerre bıraktı ve gitti."},
		{"give": {"money": 40}}]},
	"usta": {"who": ["zub"], "stage": "bench", "hold": {"zub": "hammer"}, "steps": [
		{"note": "Bu seferki kapıdan yan dönerek geçti."},
		{"note": "Tezgâha geldi, çekici eline aldı, tarttı."},
		{"who": "zub", "act": "point", "say": [["Uru.", "Ağır.", 1]]},
		{"who": "zub", "act": "look", "say": [["Zub ba", "Bizim ustalar", 3], ["ziri,", "az vurur,", 1], ["uru dela.", "çok dinler.", 2]]},
		{"choice": [
			{"text": "Göster, nasıl tutulur?", "trust": 2, "hand": "give", "say": [["Iya.", "Olur.", 1], ["Dela.", "Dinle.", 2]]},
			{"text": "Ben böyle alıştım.", "trust": 0, "say": [["Nu.", "Hayır.", 1]]},
			{"text": "Çay ister misin?", "trust": 1, "say": [["Sela?", "Su mu?", 2]]}]},
		{"note": "Çekici yerine astı. Doğru çiviye."}]},
	# --- chapter 3
	"dinle": {"who": ["zab"], "stage": "bench", "hold": {"zab": "bundle"}, "steps": [
		{"note": "Bu kez en küçükleri geldi. Elinde tanıdık bir bez vardı."},
		{"note": "Bezi tezgâhta açtı. İçinden çıkan, aldıkları taştı."},
		{"who": "zab", "act": "listen", "say": [["Tolu", "Taş", 1], ["nu tolu.", "taş değil.", 1]]},
		{"who": "zab", "act": "point", "say": [["Dela.", "Dinle.", 2], ["Nu zubi.", "Kırma.", 2]]},
		{"note": "Pirinçten iki dişli bir çatal uzattı. Dişler taşa değince uğultu değişti."},
		{"choice": [
			{"text": "Bunu bana mı veriyorsun?", "trust": 1, "hand": "give", "say": [["Timu.", "Veriyorum.", 1], ["Vasa.", "Bekliyorum.", 2]]},
			{"text": "(Çatalı iki elinle al.)", "trust": 2, "hand": "both", "say": [["Tavu.", "Teşekkür.", 2]]}]},
		{"give": {"tool": "fork", "memory_geode": "su_canlari"}}]},
	"cumle": {"who": ["zib", "zab"], "stage": "door", "steps": [
		{"note": "İki kişi geldiler. Tepsideki taşlara değil, bu kez bana baktılar."},
		{"who": "zib", "act": "point", "say": [["Su", "Sen", 1], ["tolu ba", "taşlarımızı", 2], ["zubira.", "kırıyorsun.", 2]]},
		{"who": "zab", "act": "nod", "say": [["Nu mora su.", "Sana kızgın değiliz.", 2], ["Su nu dela.", "Ama sormadın.", 2]]},
		{"choice": [
			{"text": "Bilmiyordum.", "trust": 3, "say": [["Iya.", "Evet.", 1], ["Nu dela, nu zab.", "Dinlemeyen bilmez.", 2]]},
			{"text": "Kırmayı bırakayım mı?", "trust": 2, "say": [["Nu.", "Hayır.", 1], ["Dela, zubi.", "Önce dinle, sonra vur.", 2]]},
			{"text": "Bunlar sadece taş.", "trust": -1, "say": [["Nu tolu.", "Taş değil.", 1], ["Zuva.", "Ev.", 2]]}]},
		{"who": "zab", "act": "look", "say": [["Lumi", "Anılar", 3], ["uru, uru.", "çok, çok.", 1], ["Oru zuva ba.", "Gökyüzü evimiz oldu.", 3]]}]},
	# --- chapter 4
	"kapilar": {"who": ["zub"], "stage": "window", "steps": [
		{"note": "Ubzum tek başına geldi. Çekici sormadı."},
		{"note": "Pencerenin önünde durdu. Duvara dokundu, eklem yerini buldu, parmağıyla üstünden geçti."},
		{"who": "zub", "act": "point", "say": [["Halu ba", "Kapılarımız", 3], ["uru.", "çoktu.", 1], ["Halu nu.", "Kapı kalmadı.", 3]]},
		{"who": "zub", "act": "look", "say": [["Ora vela.", "Onlar geldi.", 2], ["Ora", "Onlar", 2], ["———", "———", 9]]},
		{"note": "Çevirmen o kelimede sustu. Bozulmadı; söylemek istemiyor gibiydi."},
		{"choice": [
			{"text": "Adlarını söylemek zorunda değilsin.", "trust": 3, "say": [["Tavu.", "Sağ ol.", 2]]},
			{"text": "Kimdi onlar?", "trust": 0, "say": [["Numa nu.", "Adları yok.", 3], ["Numa zuva ba.", "Ad, bizim evimizde kaldı.", 3]]},
			{"text": "(Hiçbir şey söyleme, yanında dur.)", "trust": 3, "say": [["Iya.", "Evet.", 1]]}]},
		{"who": "zub", "act": "nod", "say": [["Zub mi", "Ben duvar ustasıyım", 2], ["halu timu.", "ama size kapı yapacağım.", 3]]}]},
	"cocuk": {"who": ["zab"], "stage": "window", "hold": {"zab": "stone"}, "steps": [
		{"note": "Zaleya bu kez yalnız geldi."},
		{"note": "Pencereye, Zuva'nın kalanına baktı. Avucunda küçük bir taş ısıtıyordu."},
		{"who": "zab", "act": "listen", "say": [["Neva mi.", "Çocukluğum.", 3], ["Numa ba", "Adlarımız", 3], ["tolu.", "taşta.", 1]]},
		{"who": "zab", "act": "point", "say": [["On dokuz.", "On dokuz.", 0]]},
		{"note": "Bu kelimeyi bizim dilimizde söyledi. Belli ki çalışmış."},
		{"choice": [
			{"text": "Bulursam sana getiririm.", "trust": 3, "say": [["Vasa.", "Beklerim.", 2]]},
			{"text": "On dokuz kişiden kaçı burada?", "trust": 1, "say": [["Tera.", "Üç.", 1]]}]}]},
	# --- chapter 5
	"sofra": {"who": ["zib", "zub", "zab"], "stage": "table", "steps": [
		{"note": "Üçü birden geldi. Ellerinde bir şey vardı."},
		{"note": "Ortası çukur, yuvarlak bir ekmek. Sandığın başına oturduk."},
		{"who": "zub", "act": "sit", "say": [["Una tolu.", "Tek taşta pişti.", 1], ["Vire.", "Al.", 1]]},
		{"who": "zib", "act": "sit", "say": [["Sela luma!", "Işıklı su!", 2], ["Zali.", "Güzel.", 1]]},
		{"note": "Çaya 'ışıklı su' diyorlar. Düzeltmedim."},
		{"choice": [
			{"text": "Bir bardak daha?", "trust": 2, "hand": "give", "say": [["Iya, iya.", "Olur, olur.", 1]]},
			{"text": "Ekmek kimin elinin biçimi?", "trust": 3, "say": [["Zuva ba.", "Bizim evin.", 2]]}]},
		{"who": "zab", "act": "nod", "say": [["Numa su", "Senin adın", 3], ["una tolu.", "bir taşta artık.", 1]]}]},
	# --- chapter 6
	"kapi": {"who": ["zib", "zub", "zab"], "stage": "door", "steps": [
		{"note": "Kapı hazır. Üç taş yuvasına oturdu, hava ılık bir ses çıkardı."},
		{"who": "zub", "act": "point", "say": [["Halu.", "Kapı.", 3], ["Zuva su.", "Senin evin.", 2]]},
		{"who": "zab", "act": "nod", "say": [["Lumi timu.", "Anıları veriyoruz.", 3], ["Vire, fera.", "Al, git.", 2], ["Zab ba", "Sözümüzü de", 2], ["vire.", "götür.", 1]]},
		{"who": "zib", "act": "look", "say": [["Vasa?", "Ya da kalır mısın?", 2]]},
		{"ending": true}]},
}

## Small talk by trust level (0 .. 4); the visitor looks around first.
const TALK := {
	"zib": [
		[[["Nema?", "Değeri ne?", 1]], [["Zerru nu.", "Zerre yok.", 1]]],
		[[["Zali tolu.", "Güzel taş.", 1]], [["Uru nema.", "Çok ediyor.", 1], ["Iya.", "Evet.", 1]]],
		[[["Zib uru.", "Yol uzun.", 1], ["Vasa ziri.", "Biraz dinleneyim.", 2]], [["Halu ba", "Kapımız", 3], ["zali.", "güzeldi.", 1]]],
		[[["Mi vela,", "Gelirken", 2], ["su dela.", "seni düşündüm.", 2]], [["Uru mora,", "Zor günlerden sonra", 3], ["uru zib.", "yol uzar.", 1]]],
		[[["Zuva mi", "Benim evim", 2], ["zib.", "yol artık.", 1], ["Duva zuva:", "İkinci evim:", 2], ["su.", "burası.", 1]]]],
	"zub": [
		[[["Uru zubi.", "Sert vuruyorsun.", 2]], [["Nu.", "Olmamış.", 1]]],
		[[["Tolu zali.", "Taş iyi.", 1], ["Zubi nu zali.", "Vuruş iyi değil.", 2]], [["Iya.", "Oldu.", 1]]],
		[[["Dela.", "Dinle.", 2], ["Tolu zab.", "Taş konuşur.", 1]], [["Zub ba", "Duvarlarımız", 2], ["uru.", "kalındı.", 1]]],
		[[["Su zubi", "Vuruşun", 2], ["zali.", "düzeldi.", 1]], [["Teru ba", "Toprağımız", 3], ["zerru.", "toz oldu.", 1]]],
		[[["Neva mi", "Oğlum olsa", 3], ["su dela.", "sana verirdim, öğretirdin.", 2]]]],
	"zab": [
		[[["…", "…", 0]], [["Zab nu.", "Söz yok.", 1]]],
		[[["Dela, dela.", "Dinliyorum.", 2]], [["Numa?", "Adı ne?", 3]]],
		[[["Una zab", "Bir kelimeni", 1], ["mi vire:", "öğrendim:", 1], ["çay.", "çay.", 0]], [["Lumi nu mora.", "Anı acı değildir.", 3], ["Mora", "Acı olan", 3], ["nu dela.", "dinlenmemesidir.", 2]]],
		[[["Uru lumi", "Çok anı", 3], ["su timu.", "geri verdin.", 1]], [["Zab ba", "Dilimiz", 2], ["una zuva.", "taşınabilen tek ev.", 2]]],
		[[["Su", "Sen", 1], ["zab ba.", "bizim sözümüzsün.", 2]]]],
}


## What the player notes when somebody drops by, by trust level.
const ARRIVALS := {
	"zib": [["Uzun olan yine eşikte durdu. Bu kez daha kısa.", "Kapıdan önce başı girdi, sonra kendisi."], ["Ziravi geldi. Pelerininde kuşağın tozu vardı.", "Ziravi. Raflara bakıp geçti, bana bakıp durdu."],
		["Ziravi kapıyı çalmadan önce bir melodi mırıldandı. Duydum.", "Ziravi bugün acele etmiyor."], ["Ziravi içeri girince pelerinini gevşetti.", "Ziravi. Artık kapıda beklemiyor."], ["Ziravi geldi. Kapıyı açarken gülümsediğimi fark ettim."]],
	"zub": [["İri olan geldi. Yer hafifçe titredi.", "İri konuk önce kapının eşiğini yokladı."], ["Ubzum. Elinde bir şey yoktu, aletlere bakıyordu.", "Ubzum geldi, tavana baktı, başını salladı."],
		["Ubzum gelirken menteşeyi elledi. Bir daha gıcırdamadı.", "Ubzum. Bugün sakalı tozlu."], ["Ubzum yanımda durdu, bir süre hiç konuşmadı. Rahatsız olmadım.", "Ubzum geldi. Çekiç yerinde mi diye baktı."], ["Ubzum elini omzuma koydu. Ağırdı, iyi geldi."]],
	"zab": [["Küçük olan kapının kenarından baktı.", "Kocaman gözler, kapı aralığında."], ["Zaleya geldi. Dizisinde yeni bir taş vardı.", "Zaleya. Duvardaki yazıları okumaya çalışıyor."],
		["Zaleya defterimi istedi. Bir harfimi düzeltti.", "Zaleya yürürken taşları şıkırdıyor."], ["Zaleya bugün iki yeni kelime sordu: 'raf' ve 'niye'.", "Zaleya geldi. Beni görünce taş dizisini çevirdi."], ["Zaleya adımı söyledi. İlk seferde, doğru."]],
}


static func arrival(id: String, level: int, rng: RandomNumberGenerator) -> String:
	var pool: Array = ARRIVALS[id][clampi(level, 0, 4)]
	return pool[rng.randi_range(0, pool.size() - 1)]


static func who(id: String) -> Dictionary:
	return PEOPLE[id]


## One small-talk line for this visitor at this trust level.
static func talk(id: String, level: int, rng: RandomNumberGenerator) -> Array:
	var pool: Array = TALK[id][clampi(level, 0, 4)]
	return pool[rng.randi_range(0, pool.size() - 1)]
