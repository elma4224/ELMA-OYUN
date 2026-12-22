class_name StoryData
extends RefCounted
## The story as a list of steps. Only the first unfinished step is open; it
## gives the notebook entry and the goal shown on screen. `when` is a list of
## conditions [kind, key, amount] that must all hold (see is_true). `gift` is
## handed out when the step is done.

const CHAPTERS := ["Eklips", "Kapıdakiler", "Yarım cümleler", "Zuva", "Sofra", "Kapı"]
const STEPS := [
	# --- 1 Eklips
	{"id": "ilk_tas", "chapter": 1, "title": "İlk taş", "goal": "Tezgâhta bir jeot kır.",
		"text": "Motor sustu, kuşak her yandan akıyor. Cevher kutusunda üç kaya, tezgâhta bir çekiç var. Bir yerden başlanır.",
		"when": [["stat", "cracked", 1]], "gift": {}},
	{"id": "isin", "chapter": 1, "title": "Pencereden geçen", "goal": "Çekim ışınıyla iki kaya yakala.",
		"text": "Işın çalışıyor. Kayayı halkada tut, kendi gelir. Acele edersen kaçıyor.",
		"when": [["stat", "caught", 2]], "gift": {}},
	{"id": "terminal", "chapter": 1, "title": "Duvardaki terminal", "goal": "Ticaret terminalinde üç taş sat.",
		"text": "Terminal dün gece kendi kendine açıldı. Kim açtı bilmiyorum. Taşa para veriyor, soru sormuyor.",
		"when": [["stat", "sold", 3]], "gift": {}},
	{"id": "bakim", "chapter": 1, "title": "Eklips de acıkır", "goal": "Enerji ünitesine bir kuvars ver.",
		"text": "Gemi kuvars yakıyor. Lumbozun altındaki ünite bir tane alınca ışıklar toparlanıyor. Hava süzgecini de arada bir silkele.",
		"when": [["stat", "charged", 1]], "gift": {}},
	{"id": "ise_gore", "chapter": 1, "title": "İşe göre alet", "goal": "Araştırma konsolunda bir kart aç, aletini terminalden al.",
		"text": "Çekiç her işi görüyor ama hiçbirini tam görmüyor. Kumtaşına başka, tozlu kabuğa başka alet gerek.",
		"when": [["tools", "", 2]], "gift": {}},
	{"id": "ugultu", "chapter": 1, "title": "Uğuldayan taş", "goal": "Toplam 12 jeot kır.",
		"text": "Kuşak bugün başka türlü. Kayaların arasında bir uğultu var, kulağımda mı, camda mı, bilemedim.",
		"when": [["stat", "cracked", 12]], "gift": {"memory_geode": "su_canlari"}},
	# --- 2 Kapıdakiler
	{"id": "ziyaret", "chapter": 2, "title": "Kapıda biri var", "goal": "Hava kilidine git, gelenle görüş.",
		"text": "Taş uğulduyor, kırmaya elim varmadı. Sonra kapıya vuruldu. Burada kapıya vuracak kimse yoktu.",
		"when": [["visit", "kapida", 1]], "gift": {}, "visit": "kapida"},
	{"id": "siparis", "chapter": 2, "title": "İlk sipariş", "goal": "Terminaldeki siparişlerden birini teslim et.",
		"text": "Terminalde yeni bir sayfa çıktı: siparişler. Altında o işaretler. Demek terminali açan da onlardı.",
		"when": [["stat", "orders", 1]], "gift": {}},
	{"id": "defter", "chapter": 2, "title": "Kelime defteri", "goal": "Araştırma: Kelime defteri.",
		"text": "Üç kelimeyi aynı sırayla söyledi. Sayıyordu. Duyduklarımı yazmaya başlıyorum.",
		"when": [["research", "word_book", 1]], "gift": {}},
	{"id": "depo", "chapter": 2, "title": "Taşlara bir oda", "goal": "Plan ekranından depoyu kur.",
		"text": "Tepsi doluyor, masanın altı da doldu. Tavanı kapalı bir oda, birkaç raf, biraz da istif yeri lazım.",
		"when": [["room", "depo", 1]], "gift": {}},
	{"id": "usta", "chapter": 2, "title": "İri konuk", "goal": "Hava kilidine git, gelenle görüş.",
		"text": "Yeni odanın duvarına dışarıdan biri dokundu. Üç kere, yavaşça. Sağlam mı diye bakıyor gibiydi.",
		"when": [["visit", "usta", 1]], "gift": {}, "visit": "usta"},
	# --- 3 Yarım cümleler
	{"id": "catal", "chapter": 3, "title": "Geri gelen taş", "goal": "Hava kilidine git, gelenle görüş.",
		"text": "Aldıkları taşın yerine bıraktıkları zerreleri hâlâ harcamadım. Ne aldıklarını bilmeden olmuyor.",
		"when": [["visit", "dinle", 1]], "gift": {}, "visit": "dinle"},
	{"id": "ilk_ani", "chapter": 3, "title": "Önce dinle", "goal": "Uğuldayan taşı rezonans çatalıyla aç.",
		"text": "Çatalı taşa değdirince uğultu inceliyor. Doğru yerde durduğumda sanki biri konuşmayı kesip bana bakıyor.",
		"when": [["memory_open", "", 1]], "gift": {}},
	{"id": "kaliplar", "chapter": 3, "title": "Ses kalıpları", "goal": "Araştırma: Ses kalıpları.",
		"text": "Yedi çan, yedi testi. Taşın içinde biri büyükannesini anlatıyor. Bunu kime sorabilirim?",
		"when": [["research", "voices", 1]], "gift": {}},
	{"id": "cumle", "chapter": 3, "title": "İlk cümle", "goal": "Hava kilidine git, gelenlerle görüş.",
		"text": "Çevirmen artık bazı cümleleri sonuna kadar getiriyor. Duymak istediğimden emin değilim.",
		"when": [["visit", "cumle", 1]], "gift": {}, "visit": "cumle"},
	# --- 4 Zuva
	{"id": "okuyucu", "chapter": 4, "title": "Kristal okuyucu", "goal": "Laboratuvarı kur.",
		"text": "Ötekiler daha sessiz. Çatal yetmiyor, küçük bir okuyucu gerek. Onun için de sarsılmayan bir oda.",
		"when": [["room", "lab", 1]], "gift": {"memory_geode": "teras"}},
	{"id": "iyi_gunler", "chapter": 4, "title": "İyi günler", "goal": "Dört anı aç.",
		"text": "Işın artık uğuldayan kayaları da seçiyor. Kırmıyorum. Çatalla açıp okuyucuya koyuyorum.",
		"when": [["memory_open", "", 4]], "gift": {}},
	{"id": "geri_ver", "chapter": 4, "title": "Sahibine", "goal": "Bir anıyı sahibine geri ver.",
		"text": "Sarı kapıyı kim boyadıysa, bu taş onun. Bir ziyarette uzatsam alır mı?",
		"when": [["memory_given", "", 1]], "gift": {}},
	{"id": "kapilar", "chapter": 4, "title": "Kapılar", "goal": "Hava kilidine git, Ubzum'la görüş.",
		"text": "Taşı iki eliyle aldı ve uzun süre başını kaldırmadı. Bir dahaki gelişinde bir şey anlatacak gibi.",
		"when": [["visit", "kapilar", 1]], "gift": {}, "visit": "kapilar"},
	{"id": "on_dokuz", "chapter": 4, "title": "On dokuz ad", "goal": "Sekiz anı aç.",
		"text": "Anıların rengi değişti. Tabelalar, kâğıtlar, kilitler. Kimse bağırmıyor. O yüzden daha zor dinleniyor.",
		"when": [["memory_open", "", 8]], "gift": {}},
	{"id": "cocuk", "chapter": 4, "title": "Zaleya", "goal": "Hava kilidine git, Zaleya'yla görüş.",
		"text": "On dokuz kişilik sınıfı gördüm. Birinin gözleri çok iriydi.",
		"when": [["visit", "cocuk", 1]], "gift": {}, "visit": "cocuk"},
	# --- 5 Sofra
	{"id": "cay", "chapter": 5, "title": "Işıklı su", "goal": "Serayı kur, Çay kartını aç.",
		"text": "Konuklara verecek bir şeyim yok. Toprağım var, ışığım var, bir avuç da tohum. Çay olur.",
		"when": [["room", "sera", 1], ["flag", "tea", 1]], "gift": {}},
	{"id": "sofra", "chapter": 5, "title": "Sofra", "goal": "Hava kilidine git, konuklarını karşıla.",
		"text": "Su kaynadı. Kapıya bakıp duruyorum. Ne zaman bu kadar bekler oldum?",
		"when": [["visit", "sofra", 1]], "gift": {}, "visit": "sofra"},
	{"id": "yardimci", "chapter": 5, "title": "Küçük yardımcı", "goal": "Dron hangarını kur.",
		"text": "Pencereden kalkınca kuşak da duruyor sanıyorum. Durmuyor. Ben konuk ağırlarken taş arayacak küçük, sessiz biri lazım.",
		"when": [["room", "dron", 1]], "gift": {}},
	{"id": "arsiv", "chapter": 5, "title": "Arşiv", "goal": "On iki anıyı aç, Arşiv kartını tamamla.",
		"text": "Taşları sıraya dizdik. Zaleya sırayı üç kere değiştirdi, üçünde de haklıydı.",
		"when": [["memory_open", "", 12], ["flag", "words_3", 1]], "gift": {}},
	# --- 6 Kapı
	{"id": "harita", "chapter": 6, "title": "Kuşağın haritası", "goal": "Gözlem kubbesini kur.",
		"text": "Aşağıdan bakınca taş görüyorum. Yukarıdan bakınca belki bir şekil görürüm. Cam tavan, bir teleskop, boş bir kâğıt.",
		"when": [["room", "kubbe", 1]], "gift": {}},
	{"id": "sokaklar", "chapter": 6, "title": "Eski adlar", "goal": "Hava kilidine git, Ziravi'yle görüş.",
		"text": "Haritada dört bölge işaretledim, adlarını da ben uydurdum. Buraların eskiden adı var mıydı, sormak aklıma gelmedi.",
		"when": [["visit", "sokaklar", 1]], "gift": {}, "visit": "sokaklar"},
	{"id": "lazer", "chapter": 6, "title": "Sabırsız makine", "goal": "Lazer platformunu araştır, terminalden al.",
		"text": "Üç ayrı araştırma bir makineye çıkıyor. Yorulmuyor, acıkmıyor, dinlemiyor. Sonuncusu aklıma takıldı.",
		"when": [["tool", "laser", 1]], "gift": {}},
	{"id": "makine", "chapter": 6, "title": "Ustanın sorusu", "goal": "Hava kilidine git, Ubzum'la görüş.",
		"text": "Lazer çalışmaya başladı. Az sonra kapı üç kere, yavaşça vuruldu. Bu vuruşu tanıyorum.",
		"when": [["visit", "makine", 1]], "gift": {}, "visit": "makine"},
	{"id": "kapi", "chapter": 6, "title": "Eve dönüş kapısı", "goal": "Araştırma: Eve dönüş kapısı.",
		"text": "Ubzum söz verdiği kapıyı çizdi. Kenarına küçük bir not düşmüş: dayanıklı olsun diye değil, açılsın diye.",
		"when": [["flag", "gate", 1]], "gift": {}},
	{"id": "karar", "chapter": 6, "title": "Karar", "goal": "Hava kilidine git.",
		"text": "Eve dönebilirim. Bunu yazınca elim durdu.",
		"when": [["ending", "", 1]], "gift": {}, "visit": "kapi"},
]

const ENDINGS := {
	"git": {"title": "Gittin", "lines": [
		"Kapı bir nefes kadar açık kaldı. Yetti.",
		"Yanında üç taş, bir defter ve kimsenin inanmayacağı bir ekmek tarifi vardı.",
		"Evde sana 'Orada ne vardı?' diye sordular. 'Komşular,' dedin.",
		"Sonra oturup baştan anlattın. Yedi çandan başladın."]},
	"kal": {"title": "Kaldın", "lines": [
		"Kapıyı kapatmadınız. Yalnızca ışığını kıstınız.",
		"Eklips'in kapısı o hafta sarıya boyandı. Eski boyayı kazımadın.",
		"Zaleya raflara on dokuz isim yazdı. Yirminci satırda seninki vardı.",
		"Sabahları üç taş ısınıyor, su kaynıyor, biri kapıya vuruyor."]},
}


static func current(state: GameState) -> Dictionary:
	for s in STEPS:
		if not s["id"] in state.story_done:
			return s
	return {}


static func chapter(state: GameState) -> int:
	var s := current(state)
	return CHAPTERS.size() if s.is_empty() else int(s["chapter"])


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
