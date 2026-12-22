class_name ResearchData
extends RefCounted
## The research tree: 24 cards in three branches (tools, collecting, visitors)
## that meet in the gate home. A card costs money and sample stones; `needs`
## lists the cards before it. `gives` is what it opens:
##   tool   the shop starts to sell this tool      room  the plan offers this room
##   flag   a rule of the game changes (GameState.has_flag)
## A card may also bring a drone part to the terminal (DroneData.PARTS, `card`).
## `at` is the card's place on the chart (column 0-7, row inside the branch).

const BRANCHES := {
	"tools": {"name": "Aletler", "colour": Color("c96f40")},
	"collect": {"name": "Toplama", "colour": Color("4a7f86")},
	"visitors": {"name": "Yabancılar", "colour": Color("8a6cb4")},
}

const NODES := {
	# --- tools
	"soft_blow": {"branch": "tools", "at": Vector2i(0, 0), "name": "Yumuşak vuruş", "text": "Kumtaşı sert vuruşta dağılıyor. Ucuna kauçuk geçirilmiş bir tokmak dene.",
		"cost": 20, "stones": {}, "needs": [], "gives": {"tool": "mallet"}},
	"brushing": {"branch": "tools", "at": Vector2i(0, 1), "name": "Önce temizle", "text": "Kuşaktan gelen taşların yarısı toz içinde. Desen tozun altında kalıyor.",
		"cost": 20, "stones": {&"quartz": 1}, "needs": [], "gives": {"tool": "brush"}},
	"splitting": {"branch": "tools", "at": Vector2i(1, 0), "name": "Katman ayırma", "text": "Arduvaz sayfa sayfa açılıyor. Geniş ağızlı bir kama iki sayfayı birden ayırır.",
		"cost": 60, "stones": {&"citrine": 1, &"rose_quartz": 1}, "needs": ["soft_blow"], "gives": {"tool": "wedge"}},
	"listening": {"branch": "tools", "at": Vector2i(2, 0), "name": "Taşı dinlemek", "text": "Demir damarlı kabukta zayıf noktayı gözle seçemezsin. Dinleyici sesinden bulur.",
		"cost": 110, "stones": {&"turquoise": 2}, "needs": ["splitting"], "gives": {"tool": "probe"}},
	"warming": {"branch": "tools", "at": Vector2i(2, 1), "name": "Isıl işlem", "text": "Buz kabuklu taşlar keskiyi kaydırıyor. Önce ısıt, sonra vur.",
		"cost": 120, "stones": {&"rose_quartz": 2, &"quartz": 3}, "needs": ["brushing"], "gives": {"tool": "heat_gun"}},
	"polishing": {"branch": "tools", "at": Vector2i(3, 1), "name": "Parlatma", "text": "Yabancılar parlatılmış taşa daha çok para veriyor.",
		"cost": 190, "stones": {&"citrine": 2, &"turquoise": 1}, "needs": ["warming"], "gives": {"tool": "polisher"}},
	"diamond_tip": {"branch": "tools", "at": Vector2i(3, 0), "name": "Elmas uç", "text": "Doğru yere küçük bir delik açarsan kabuk iki vuruş erken kırılır.",
		"cost": 230, "stones": {&"malachite": 2, &"lapis": 1}, "needs": ["listening"], "gives": {"tool": "drill"}},
	"laser": {"branch": "tools", "at": Vector2i(5, 0), "name": "Lazer platformu", "text": "Taşı senin yerine kıran bir makine. Sen uyurken de çalışır.",
		"cost": 900, "stones": {&"ruby": 3, &"lapis": 3}, "needs": ["diamond_tip", "polishing", "drone_two"], "gives": {"tool": "laser"}},
	# --- collecting
	"big_tray": {"branch": "collect", "at": Vector2i(0, 0), "name": "Geniş tepsi", "text": "Sekiz göz yetmiyor. Tepsiye bir kat daha çık.",
		"cost": 30, "stones": {}, "needs": [], "gives": {"flag": "big_tray"}},
	"strong_beam": {"branch": "collect", "at": Vector2i(1, 0), "name": "Uzağı görmek", "text": "Dronun gözü yalnızca yakını seçiyor. Geniş mercekle tarayıcı uzaktaki taşları da bulur.",
		"cost": 40, "stones": {&"amethyst": 2}, "needs": ["big_tray"], "gives": {}},
	"dust": {"branch": "collect", "at": Vector2i(1, 1), "name": "Kristal tozu", "text": "Kırıntıyı çöpe atma. Enerji ünitesi kristal tozuyla da çalışıyor.",
		"cost": 40, "stones": {&"quartz": 2}, "needs": ["big_tray"], "gives": {"tool": "vacuum"}},
	"deep_bin": {"branch": "collect", "at": Vector2i(2, 0), "name": "Derin kasa", "text": "Cevher kutusuna on taş sığar.",
		"cost": 110, "stones": {&"citrine": 2}, "needs": ["strong_beam"], "gives": {"flag": "deep_bin"}},
	"drone_bay": {"branch": "collect", "at": Vector2i(3, 0), "name": "Dron hangarı", "text": "Otopilot kartı takılan dron, sen tezgâhtayken de taş toplar. Yeni dronlar için bir oda gerek.",
		"cost": 220, "stones": {&"turquoise": 2, &"malachite": 1}, "needs": ["deep_bin"], "gives": {"room": "dron"}},
	"far_map": {"branch": "collect", "at": Vector2i(3, 1), "name": "Uzak harita", "text": "Kubbeden bakınca kuşağın katları ayırt ediliyor. İstasyonu istediğin yere sürükle.",
		"cost": 200, "stones": {&"lapis": 1}, "needs": ["dust"], "gives": {"room": "kubbe"}},
	"drone_two": {"branch": "collect", "at": Vector2i(4, 0), "name": "Üçüncü dron", "text": "Kendi uçan iki dronun olursa biri taş ararken öteki tepsiyi depoya taşır, türüne göre rafa dizer.",
		"cost": 260, "stones": {&"lapis": 2, &"malachite": 2}, "needs": ["drone_bay"], "gives": {"flag": "drone_two"}},
	"careful_drone": {"branch": "collect", "at": Vector2i(5, 1), "name": "Seçici dron", "text": "Yakın göz takılan dron uğuldayan taşları da tanıyor.",
		"cost": 420, "stones": {&"ruby": 1, &"lapis": 2}, "needs": ["drone_two", "far_map"], "gives": {"flag": "careful_drone"}},
	# --- visitors
	"word_book": {"branch": "visitors", "at": Vector2i(0, 0), "name": "Kelime defteri", "text": "Hep aynı sesleri kullanıyorlar. Yazarsan ne dediklerini çözebilirsin.",
		"cost": 30, "stones": {}, "needs": [], "gives": {"flag": "words_1"}},
	"greenhouse": {"branch": "visitors", "at": Vector2i(1, 1), "name": "Yeşil köşe", "text": "Konuklar bitkilerine uzun uzun baktı. Bir sera kurabilirsin.",
		"cost": 90, "stones": {&"quartz": 3}, "needs": ["word_book"], "gives": {"room": "sera"}},
	"weighing": {"branch": "visitors", "at": Vector2i(1, 0), "name": "Terazi dili", "text": "Sayıları ağırlıkla gösteriyorlar. Anlaşmak için terazi lazım.",
		"cost": 80, "stones": {&"rose_quartz": 2}, "needs": ["word_book"], "gives": {"tool": "scale"}},
	"voices": {"branch": "visitors", "at": Vector2i(2, 0), "name": "Ses kalıpları", "text": "Aynı kelimeyi başka tonda söyleyince anlamı değişiyormuş.",
		"cost": 140, "stones": {&"turquoise": 2, &"amethyst": 2}, "needs": ["weighing"], "gives": {"flag": "words_2"}},
	"reader": {"branch": "visitors", "at": Vector2i(3, 0), "name": "Kristal okuyucu", "text": "Uğuldayan taşın içinde bir desen var. Okumak için laboratuvar lazım.",
		"cost": 220, "stones": {&"amethyst": 3, &"malachite": 1}, "needs": ["voices"], "gives": {"room": "lab"}},
	"tea": {"branch": "visitors", "at": Vector2i(3, 1), "name": "Çay", "text": "Çayın kokusunu alınca durup baktılar. Seviyorlar galiba.",
		"cost": 130, "stones": {&"rose_quartz": 2, &"citrine": 2}, "needs": ["greenhouse"], "gives": {"flag": "tea"}},
	"archive": {"branch": "visitors", "at": Vector2i(5, 0), "name": "Arşiv", "text": "Anıları sıraya koyunca Zuva'da ne olduğu anlaşılıyor.",
		"cost": 480, "stones": {&"ruby": 1, &"lapis": 2, &"amethyst": 4}, "needs": ["reader", "tea"], "gives": {"flag": "words_3"}},
	"gate": {"branch": "visitors", "at": Vector2i(7, 0), "name": "Eve dönüş kapısı", "text": "Şimdiye kadar öğrendiklerinle eve bir kapı açabilirsin.",
		"cost": 1300, "stones": {&"ruby": 3, &"lapis": 4, &"malachite": 4}, "needs": ["laser", "careful_drone", "archive"], "gives": {"flag": "gate"}},
}


static func info(id: String) -> Dictionary:
	return NODES[id]


static func ids() -> Array:
	return NODES.keys()


static func in_branch(branch: String) -> Array:
	return NODES.keys().filter(func(id: String) -> bool: return NODES[id]["branch"] == branch)
