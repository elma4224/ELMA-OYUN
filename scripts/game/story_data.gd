class_name StoryData
extends RefCounted
## The story as a list of steps. Only the first unfinished step is open; it
## gives the notebook entry and the goal shown on screen. `when` is a list of
## conditions [kind, key, amount] that must all hold (see is_true). `gift` is
## handed out when the step is done.

const CHAPTERS := ["Eklips", "Kapıdakiler", "Yarım cümleler", "Zuva", "Sofra", "Kapı"]
## The opening film (OpeningFilm.SCENES): from, to (seconds of the scene), what the player remembers.
const FILM := {
	"kusak": [[1.5, 5.3, "Eklips'le taş kuşağının haritasını çıkarıyordum."], [6.3, 10.3, "Günlerdir tek bir gemi görmemiştim."]],
	"pencere": [[0.8, 6.6, "Önümde yarısı kopmuş bir gezegen belirdi. Haritada adı yazmıyordu."]],
	"carpma": [[0.3, 2.5, "Arkama bakmak aklıma gelmedi."]],
	"karanlik": [[1.5, 4.8, "Önce motorlar sustu, sonra ışıklar gitti."]],
	"dusus": [[0.4, 4.1, "Meğer altımda küçük bir uydu varmış."]],
	"uyanis": [[2.8, 6.4, "Ne kadar baygın kaldım, bilmiyorum."], [8.0, 11.6, "Eklips ayakta, hava var. Motorlardan ses yok."]],
}
const QUIET := "Şimdilik sakin"                 # over the goal while a guest of the story is still on the way
const NOT_YET := "Birazdan biri gelir. O zamana kadar işine bak."
## Where the work of a step is done, for the pin that shows the way there the
## first time (Tutor.goal_place).
const PLACES := {"ilk_tas": "workbench", "isin": "drone_desk", "terminal": "trade_kiosk", "bakim": "power_unit", "ayak": "airlock_door", "ise_gore": "research_desk",
	"topal_dron": "drone_stand", "siparis": "trade_kiosk", "defter": "research_desk", "depo": "station_plan", "ilk_ani": "workbench", "kaliplar": "research_desk",
	"okuyucu": "station_plan", "iyi_gunler": "crystal_reader", "cay": "station_plan", "yardimci": "station_plan", "arsiv": "research_desk", "harita": "station_plan",
	"lazer": "research_desk", "kapi": "research_desk", "karar": "airlock_door"}
const STEPS := [
	# --- 1 Eklips
	{"id": "ilk_tas", "chapter": 1, "title": "İlk taş", "goal": "Tezgâhta bir jeot kır.",
		"text": "Eklips küçük bir uyduya düştü, motorlar çalışmıyor. Cevher kutusunda üç kaya, tezgâhta da bir çekiç var. Bunlarla başlayayım.",
		"when": [["stat", "cracked", 1]], "gift": {}},
	{"id": "isin", "chapter": 1, "title": "Dışarıdaki taşlar", "goal": "Dronla çıkıp iki taş getir.",
		"text": "Geminin küçük bir dronu var, sağlam görünüyor. Kumandası sol pencerenin önünde. Dışarıdaki taşları onunla toplarım.",
		"when": [["stat", "caught", 2]], "gift": {}},
	{"id": "terminal", "chapter": 1, "title": "Duvardaki terminal", "goal": "Ticaret terminalinde üç taş sat.",
		"text": "Terminal dün gece kendi kendine açıldı, kim açtı bilmiyorum. Taşa para veriyormuş. Birkaç tane satıp bakacağım.",
		"when": [["stat", "sold", 3]], "gift": {}},
	{"id": "bakim", "chapter": 1, "title": "Geminin yakıtı", "goal": "Enerji ünitesine bir kuvars ver.",
		"text": "Gemi kuvars yakıyor. Lumbozun altındaki ünite bir tane alınca ışıklar toparlanıyor. Hava süzgecini de arada bir silkele.",
		"when": [["stat", "charged", 1]], "gift": {}},
	{"id": "ayak", "chapter": 1, "title": "Sallanan zemin", "goal": "Hava kilidinden dışarı çık, geminin ayağını sık.",
		"text": "Yürürken zemin hafif sallanıyor. Dışarıdaki ayaklardan biri gevşemiş olmalı. Çıkıp bir bakayım.",
		"when": [["flag", "saw_one", 1]], "gift": {}},
	{"id": "ise_gore", "chapter": 1, "title": "İşe göre alet", "goal": "Araştırma konsolunda bir kart aç, aletini terminalden al.",
		"text": "Çekiçle hepsi kırılıyor ama temiz çıkmıyor. Kumtaşı için ayrı, tozlu kabuk için ayrı alet lazım.",
		"when": [["tools", "", 2]], "gift": {"fault": "jet"}},
	{"id": "topal_dron", "chapter": 1, "title": "Topal dron", "goal": "Dronu kaidesinde tamir et.",
		"text": "Dron yalpalıyor, motorlarından biri takılıyor galiba. Kaidenin yanında bir el kitabı asılı. Ona baka baka hallederim.",
		"when": [["stat", "mended", 1]], "gift": {}},
	{"id": "ugultu", "chapter": 1, "title": "Uğuldayan taş", "goal": "Toplam 12 jeot kır.",
		"text": "Bugün kayaların arasından bir uğultu geliyor. Kulağım mı çınlıyor, cam mı titriyor, anlamadım.",
		"when": [["stat", "cracked", 12]], "gift": {"memory_geode": "su_canlari"}},
	# --- 2 Kapıdakiler
	{"id": "ziyaret", "chapter": 2, "title": "Kapıda biri var", "goal": "Hava kilidine git, gelenle görüş.",
		"text": "Taş uğulduyordu, kırmaya elim varmadı. Sonra kapı çaldı. Tepede gördüğüm o uzun boylu gelmiş olmalı.",
		"when": [["visit", "kapida", 1]], "gift": {}, "visit": "kapida"},
	{"id": "siparis", "chapter": 2, "title": "İlk sipariş", "goal": "Terminaldeki siparişlerden birini teslim et.",
		"text": "Terminale siparişler diye yeni bir sayfa gelmiş. Altında onların işaretleri var. Terminali de onlar açmış herhalde.",
		"when": [["stat", "orders", 1]], "gift": {}},
	{"id": "defter", "chapter": 2, "title": "Kelime defteri", "goal": "Araştırma: Kelime defteri.",
		"text": "Üç kelimeyi hep aynı sırayla söyledi, galiba sayıyordu. Duyduklarımı yazmaya başlıyorum.",
		"when": [["research", "word_book", 1]], "gift": {}},
	{"id": "depo", "chapter": 2, "title": "Taşlara bir oda", "goal": "Plan ekranından depoyu kur.",
		"text": "Tepsi doluyor, masanın altında da yer kalmadı. Rafı ve istif yeri olan bir oda lazım.",
		"when": [["room", "depo", 1]], "gift": {}},
	{"id": "usta", "chapter": 2, "title": "İri konuk", "goal": "Hava kilidine git, gelenle görüş.",
		"text": "Biri yeni odanın duvarına dışarıdan üç kere yavaşça vurdu. Sağlam mı diye bakıyordu sanki.",
		"when": [["visit", "usta", 1]], "gift": {}, "visit": "usta"},
	# --- 3 Yarım cümleler
	{"id": "catal", "chapter": 3, "title": "Geri gelen taş", "goal": "Hava kilidine git, gelenle görüş.",
		"text": "Götürdükleri taş için bıraktıkları zerreleri hâlâ harcamadım. O taşın ne olduğunu bilmeden içime sinmiyor.",
		"when": [["visit", "dinle", 1]], "gift": {}, "visit": "dinle"},
	{"id": "ilk_ani", "chapter": 3, "title": "Önce dinle", "goal": "Tezgâha otur, çatalı al (8 tuşu). Uğuldayan taşı onunla aç.",
		"text": "Çatalı taşa değdirince uğultu inceliyor. Doğru yeri bulunca bir an kesiliyor, sanki biri beni duymuş gibi.",
		"when": [["memory_open", "", 1]], "gift": {}},
	{"id": "kaliplar", "chapter": 3, "title": "Ses kalıpları", "goal": "Araştırma: Ses kalıpları.",
		"text": "Taşın içinde biri büyükannesini anlatıyor. Kuyunun başında yedi çan, yanında yedi testi varmış. Bunu kime sorsam?",
		"when": [["research", "voices", 1]], "gift": {}},
	{"id": "cumle", "chapter": 3, "title": "İlk cümle", "goal": "Hava kilidine git, gelenlerle görüş.",
		"text": "Çevirmen artık bazı cümleleri baştan sona çeviriyor. Ne diyeceklerini merak ediyorum, biraz da çekiniyorum.",
		"when": [["visit", "cumle", 1]], "gift": {}, "visit": "cumle"},
	# --- 4 Zuva
	{"id": "okuyucu", "chapter": 4, "title": "Kristal okuyucu", "goal": "Laboratuvarı kur.",
		"text": "Öbür taşların sesi daha kısık, çatal yetmiyor. Kristal okuyucu lazım, onu da sarsılmayan bir odaya kurmam gerek.",
		"when": [["room", "lab", 1]], "gift": {"memory_geode": "teras"}},
	{"id": "iyi_gunler", "chapter": 4, "title": "İyi günler", "goal": "Dört anı aç.",
		"text": "Kuşakta uğuldayan taşlar da var artık. Onları kırmıyorum, çatalla açıp okuyucuya koyuyorum.",
		"when": [["memory_open", "", 4]], "gift": {}},
	{"id": "geri_ver", "chapter": 4, "title": "Sahibine", "goal": "Bir anıyı sahibine geri ver.",
		"text": "Bu taş, sarı kapıyı boyayanın. Geldiğinde uzatsam alır mı acaba?",
		"when": [["memory_given", "", 1]], "gift": {}},
	{"id": "kapilar", "chapter": 4, "title": "Kapılar", "goal": "Hava kilidine git, Ubzum'la görüş.",
		"text": "Taşı iki eliyle aldı ve uzun süre başını kaldırmadı. Bir dahaki gelişinde bir şey anlatacak gibi.",
		"when": [["visit", "kapilar", 1]], "gift": {}, "visit": "kapilar"},
	{"id": "on_dokuz", "chapter": 4, "title": "On dokuz ad", "goal": "Sekiz anı aç.",
		"text": "Son anılar iç açıcı değil, hep tabelalardan ve kilitlerden söz ediyorlar. Kimse bağırmıyor ama dinlerken zorlanıyorum.",
		"when": [["memory_open", "", 8]], "gift": {}},
	{"id": "cocuk", "chapter": 4, "title": "Zaleya", "goal": "Hava kilidine git, Zaleya'yla görüş.",
		"text": "On dokuz kişilik sınıfı gördüm. Birinin gözleri çok iriydi.",
		"when": [["visit", "cocuk", 1]], "gift": {}, "visit": "cocuk"},
	# --- 5 Sofra
	{"id": "cay", "chapter": 5, "title": "Işıklı su", "goal": "Serayı kur, Çay kartını aç.",
		"text": "Konuklara ikram edecek bir şeyim yok. Bir avuç tohumum var, sera kurarsam çay yetiştirebilirim.",
		"when": [["room", "sera", 1], ["flag", "tea", 1]], "gift": {}},
	{"id": "sofra", "chapter": 5, "title": "Sofra", "goal": "Hava kilidine git, konuklarını karşıla.",
		"text": "Su kaynadı, gözüm kapıda. Eskiden böyle misafir beklemezdim.",
		"when": [["visit", "sofra", 1]], "gift": {}, "visit": "sofra"},
	{"id": "yardimci", "chapter": 5, "title": "Küçük yardımcı", "goal": "Dron hangarını kur.",
		"text": "Ben konuklarla otururken dışarıda taş toplayan yok. Kendi başına uçan bir dron olsa o toplar.",
		"when": [["room", "dron", 1]], "gift": {}},
	{"id": "otopilot", "chapter": 5, "title": "Kendi uçan dron", "goal": "Bir drona otopilot kartı tak, bilgisayardan yükle.",
		"text": "Yeni dron parça parça bir kutuda geldi. Önce onu toplayacağım. Otopilot kartı terminalde satılıyor.",
		"when": [["auto", "", 1]], "gift": {}},
	{"id": "arsiv", "chapter": 5, "title": "Arşiv", "goal": "On iki anıyı aç, Arşiv kartını tamamla.",
		"text": "Taşları sıraya dizdik. Zaleya sırayı üç kere değiştirdi, üçünde de haklıydı.",
		"when": [["memory_open", "", 12], ["flag", "words_3", 1]], "gift": {}},
	# --- 6 Kapı
	{"id": "harita", "chapter": 6, "title": "Kuşağın haritası", "goal": "Gözlem kubbesini kur.",
		"text": "Uydu döndükçe tepemizden geçen taşlar değişiyor. Cam tavanlı bir oda kurup teleskopla bakarsam kuşağın haritasını çizebilirim.",
		"when": [["room", "kubbe", 1]], "gift": {}},
	{"id": "sokaklar", "chapter": 6, "title": "Eski adlar", "goal": "Hava kilidine git, Ziravi'yle görüş.",
		"text": "Haritada dört bölge işaretledim, adlarını da ben uydurdum. Buraların eskiden adı var mıydı, sormak aklıma gelmedi.",
		"when": [["visit", "sokaklar", 1]], "gift": {}, "visit": "sokaklar"},
	{"id": "lazer", "chapter": 6, "title": "Kendi kıran makine", "goal": "Lazer platformunu araştır, terminalden al.",
		"text": "Üç ayrı araştırma aynı makineye çıkıyor. Hiç yorulmadan taş kırıyor ama önce dinlemiyor, o yüzden içim rahat değil.",
		"when": [["tool", "laser", 1]], "gift": {}},
	{"id": "makine", "chapter": 6, "title": "Ustanın sorusu", "goal": "Hava kilidine git, Ubzum'la görüş.",
		"text": "Lazer çalışmaya başladı. Az sonra biri kapıya üç kere yavaşça vurdu. Böyle vuran Ubzum'dur.",
		"when": [["visit", "makine", 1]], "gift": {}, "visit": "makine"},
	{"id": "kapi", "chapter": 6, "title": "Eve dönüş kapısı", "goal": "Araştırma: Eve dönüş kapısı.",
		"text": "Ubzum söz verdiği kapıyı çizmiş. Kenarına da küçük bir not yazmış: kolay açılsın.",
		"when": [["flag", "gate", 1]], "gift": {}},
	{"id": "karar", "chapter": 6, "title": "Karar", "goal": "Hava kilidine git.",
		"text": "Artık eve dönebilirim. Yazdım ama ne yapacağımı bilmiyorum.",
		"when": [["ending", "", 1]], "gift": {}, "visit": "kapi"},
]

const ENDINGS := {
	"git": {"title": "Gittin", "lines": [
		"Kapı birkaç saniye açık kaldı, geçmene yetti.",
		"Yanında üç taşla defterin vardı. Defterin arasında da taşta pişen ekmeğin tarifi.",
		"Evde 'Orada ne vardı?' diye sordular. 'Komşularım vardı,' dedin.",
		"Sonra oturup yedi çandan başladın, hepsini anlattın."]},
	"kal": {"title": "Kaldın", "lines": [
		"Kapı açık kaldı, ışığını kıstınız.",
		"O hafta Eklips'in kapısını sarıya boyadınız. Eski boyayı kazımadın.",
		"Zaleya raflara on dokuz isim yazdı. Yirminci sıraya da seninkini ekledi.",
		"Şimdi sabahları üç taşı ısıtıp çay suyu koyuyorsun. Çok geçmeden kapı çalıyor."]},
}


static func current(state: GameState) -> Dictionary:
	for s in STEPS:
		if not s["id"] in state.story_done:
			return s
	return {}


static func chapter(state: GameState) -> int:
	var s := current(state)
	return CHAPTERS.size() if s.is_empty() else int(s["chapter"])


## What to do now, in words. A guest who is not there yet cannot be let in: until
## then the player goes on with their work.
static func goal(step: Dictionary, state: GameState) -> String:
	return NOT_YET if on_the_way(step, state) else String(step["goal"])


## Where it is done (interact id), "" when there is no one place.
static func place(step: Dictionary, state: GameState) -> String:
	if step.has("visit"):
		return "" if on_the_way(step, state) else "airlock_door"
	return PLACES.get(step.get("id", ""), "")


static func title(step: Dictionary, state: GameState) -> String:
	return QUIET if on_the_way(step, state) else String(step["title"])


## Whether the step waits for a guest who has not knocked yet.
static func on_the_way(step: Dictionary, state: GameState) -> bool:
	return step.has("visit") and state.caller != "story:" + String(step["visit"])


## The story visit waiting at the airlock now, or "".
static func waiting_visit(state: GameState) -> String:
	var s := current(state)
	return "" if s.is_empty() else String(s.get("visit", ""))


static func is_done(step: Dictionary, state: GameState) -> bool:
	for c in step["when"]:
		if not is_true(c, state):
			return false
	return true


static func is_true(c: Array, state: GameState) -> bool:
	return progress(c, state) >= int(c[2])


## How far a condition is, in its own units ("3 of 8").
static func progress(c: Array, state: GameState) -> int:
	var key: String = c[1]
	match String(c[0]):
		"stat":
			return int(state.stats.get(key, 0))
		"tools":
			return state.tools.size()
		"tool":
			return 1 if state.has_tool(key) else 0
		"research":
			return 1 if key in state.research else 0
		"room":
			return 1 if state.has_room(key) else 0
		"flag":
			return 1 if state.has_flag(key) else 0
		"visit":
			return 1 if key in state.visits else 0
		"memory_open":
			return state.memories_with(["open", "given"]).size()
		"memory_given":
			return state.memories_with(["given"]).size()
		"auto":
			return state.drone_count()
		"ending":
			return 1 if state.ending != "" else 0
	push_error("unknown story condition %s" % c)
	return 0


## "3 / 8" for goals that count something, "" for the others.
static func progress_text(step: Dictionary, state: GameState) -> String:
	for c in step["when"]:
		if int(c[2]) > 1:
			return "%d / %d" % [mini(progress(c, state), int(c[2])), int(c[2])]
	return ""


static func reward(step: Dictionary, state: GameState) -> void:
	var g: Dictionary = step["gift"]
	if g.has("money"):
		state.add_money(int(g["money"]))
	if g.has("memory_geode"):
		state.add_memory_geode(g["memory_geode"])
	if g.has("fault") and state.drones[0]["fault"] == "":
		state.break_drone(0, g["fault"])


## The next memory stone the belt may bring, or "". Good days come in chapter
## 4 up to the sixth, the others only after four cards were opened; one
## humming stone at a time, some rocks apart.
static func next_memory(state: GameState) -> String:
	if not state.has_tool("fork") or state.has_memory_geode() or not state.has_room("lab") or int(state.stats["cracked"]) < state.memory_due:
		return ""
	for id in MemoryData.ORDER:
		if state.memories.has(id):
			continue
		if MemoryData.info(id)["dark"] and state.memories_with(["open", "given"]).size() < 4:
			return ""
		return id
	return ""
