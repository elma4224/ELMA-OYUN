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
## "{ad}" in a text is the player's own name.
## `act` is the visitor's gesture: look, count, wrap, nod, listen, sit, point.
## A scene may name its place ("stage": door, bench, window, table, sign) and what the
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
	"sokaklar": {"who": ["zib"], "stage": "window", "steps": [
		{"note": "Ziravi kuşağın haritasını görmek istedi. Kâğıdı pencereye dayadım."},
		{"note": "‘Kehribar Kıyı’ yazdığım yere parmağını koydu, uzun uzun baktı."},
		{"who": "zib", "act": "look", "say": [["Nu numa.", "Adı bu değil.", 3], ["Sela Halu.", "Su Kapısı.", 3]]},
		{"who": "zib", "act": "count", "say": [["Una zib,", "Bir yol,", 1], ["duva zub,", "iki duvar,", 2], ["uru neva.", "bir sürü çocuk.", 3]]},
		{"note": "Taş yığını sandığım yer bir mahalleymiş."},
		{"choice": [
			{"text": "Sen söyle, ben öyle yazayım.", "trust": 3, "hand": "give", "say": [["Iya.", "Olur.", 1], ["Zib ba,", "Bizim yolumuz,", 2], ["numa ba.", "bizim adımız.", 3]]},
			{"text": "Sormadan ad takmışım. Kusura bakma.", "trust": 3, "say": [["Su nu ora.", "Sen onlar değilsin.", 2], ["Su dela.", "Sen soruyorsun.", 2]]},
			{"text": "Haritada böyle kalsın, daha kolay.", "trust": -1, "say": [["Iya.", "Evet.", 1], ["Ora zab.", "Onlar da öyle derdi.", 2]]}]},
		{"note": "Kalemi aldı, dört bölgenin yanına dört ad yazdı. Elim o adları silmeye varmaz."}]},
	"makine": {"who": ["zub"], "stage": "bench", "steps": [
		{"note": "Ubzum bu kez bana değil, lazere baktı."},
		{"note": "Elini uzattı, dokunmadan geri çekti."},
		{"who": "zub", "act": "point", "say": [["Zubi, zubi.", "Kırıyor, kırıyor.", 2], ["Nu dela.", "Hiç dinlemiyor.", 2]]},
		{"who": "zub", "act": "look", "say": [["Teru ba", "Toprağımızı", 3], ["ora", "onlar", 2], ["una luma", "tek bir ışıkla", 2], ["zubi.", "açtı.", 2]]},
		{"note": "Makinenin vınlamasından başka ses kalmadı."},
		{"choice": [
			{"text": "Uğuldayan taşa hiç değmeyecek. Söz.", "trust": 3, "hand": "both", "say": [["Zab?", "Söz mü?", 1], ["…Iya. Zab.", "…Peki. Söz.", 1]]},
			{"text": "İstersen fişini çekerim.", "trust": 2, "say": [["Nu.", "Yok.", 1], ["Una zubi,", "O kırsın,", 2], ["su dela.", "sen dinle.", 2]]},
			{"text": "Bu yalnızca bir makine.", "trust": -1, "say": [["Iya.", "Evet.", 1], ["Ora zab.", "Onlar da öyle derdi.", 2]]}]},
		{"note": "Cebinden tebeşir çıkardı, makinenin ayağına küçük bir kulak çizdi."}]},
	"kapi": {"who": ["zib", "zub", "zab"], "stage": "door", "steps": [
		{"note": "Kapı hazır. Üç taş yuvasına oturdu, hava ılık bir ses çıkardı."},
		{"who": "zub", "act": "point", "say": [["Halu.", "Kapı.", 3], ["Zuva su.", "Senin evin.", 2]]},
		{"who": "zab", "act": "nod", "say": [["Lumi timu.", "Anıları veriyoruz.", 3], ["Vire, fera.", "Al, git.", 2], ["Zab ba", "Sözümüzü de", 2], ["vire.", "götür.", 1]]},
		{"who": "zib", "act": "look", "say": [["Vasa?", "Ya da kalır mısın?", 2]]},
		{"ending": true}]},
}

## Small talk by trust level (0 .. 4). An entry is a line, or a question with
## the player's own answers to it ({"say", "choice"}).
const TALK := {
	"zib": [
		[[["Nema?", "Değeri ne?", 1]], [["Zerru nu.", "Zerre yok.", 1]], [["Tera tolu.", "Üç taş.", 1], ["Iya.", "Evet.", 1]], [["Zib uru.", "Yol uzun.", 1]]],
		[[["Zali tolu.", "Güzel taş.", 1]], [["Uru nema.", "Çok ediyor.", 1], ["Iya.", "Evet.", 1]],
			[["Duva vire,", "İki al,", 1], ["una timu.", "bir ver.", 1], ["Nu?", "Olmaz mı?", 1]],
			[["Mi nu vasa.", "Ben beklemem.", 2], ["…Ziri vasa.", "…Biraz beklerim.", 2]],
			{"say": [["Su una?", "Tek başına mısın?", 1]], "choice": [
				{"text": "Evet. Bir ben kaldım.", "trust": 1, "say": [["Mi una.", "Ben de tektim.", 1]]},
				{"text": "Şu anda değilim.", "trust": 2, "say": [["…Iya.", "…Doğru.", 1]]},
				{"text": "(Cevap verme.)", "trust": 0, "say": [["Zab nu.", "Peki, sormadım.", 1]]}]}],
		[[["Zib uru.", "Yol uzun.", 1], ["Vasa ziri.", "Biraz dinleneyim.", 2]], [["Halu ba", "Kapımız", 3], ["zali.", "güzeldi.", 1]],
			[["Zerru timu,", "Zerre verirsin,", 1], ["zerru vire.", "zerre alırsın.", 1], ["Zab timu,", "Söz verirsin,", 1], ["una vire.", "bir kere alırsın.", 1]],
			[["Una zib,", "Bir yol var,", 1], ["nu fera,", "kimse gitmiyor,", 2], ["nu zib.", "yol sayılmaz.", 1]],
			[["Nema nu:", "Satılık değil:", 1], ["lumi.", "anılar.", 3], ["Tolu, iya.", "Taş, olur.", 1]]],
		[[["Mi vela,", "Gelirken", 2], ["su dela.", "seni düşündüm.", 2]], [["Uru mora,", "Zor günlerden sonra", 3], ["uru zib.", "yol uzar.", 1]],
			[["Halu nu,", "Kapı gitti,", 3], ["zab ba.", "lafı bize kaldı.", 2]],
			[["Una halu", "Bir kapı", 3], ["vasa,", "bekliyorsa,", 2], ["zib ziri.", "yol kısalır.", 1]],
			{"say": [["Zuva su?", "Senin evin nerede?", 2], ["Uru zib?", "Uzak mı?", 1]], "choice": [
				{"text": "Uzak. Suyu bol, mavi bir yer.", "trust": 1, "say": [["Uru sela…", "Suyu bol…", 2], ["Zali.", "Güzel olmalı.", 1]]},
				{"text": "Şu sıra burası.", "trust": 2, "say": [["Iya.", "Evet.", 1], ["Zuva nu una.", "Ev bir tane olmaz.", 2]]},
				{"text": "Yolunu unuttum sanırım.", "trust": 1, "say": [["Nu.", "Unutmazsın.", 1], ["Zib vasa.", "Yol bekler.", 2]]}]}],
		[[["Zuva mi", "Benim evim", 2], ["zib.", "yol artık.", 1], ["Duva zuva:", "İkinci evim:", 2], ["su.", "burası.", 1]],
			[["Uru halu,", "Çok kapı gördüm,", 3], ["una halu", "beni bekleyen", 3], ["vasa.", "bir bu var.", 2]],
			[["Sela luma?", "Çay var mı?", 2], ["Nema?", "Kaça?", 1], ["…Nu, nu.", "…Şaka, şaka.", 1]],
			[["Zuva su", "Evine", 2], ["fera?", "gidecek misin?", 2], ["Nu zab.", "Söyleme.", 1], ["Mi nu dela.", "Duymamış olayım.", 2]]]],
	"zub": [
		[[["Uru zubi.", "Sert vuruyorsun.", 2]], [["Nu.", "Olmamış.", 1]], [["Tolu dela.", "Taş duyar.", 2]], [["Hm.", "Hım.", 0], ["Zub.", "Duvar.", 2]]],
		[[["Tolu zali.", "Taş iyi.", 1], ["Zubi nu zali.", "Vuruş iyi değil.", 2]], [["Iya.", "Oldu.", 1]],
			[["Una zubi,", "Bir vuruş,", 2], ["tera dela.", "üç dinleyiş.", 2]],
			[["Zub su", "Duvarın", 2], ["ziri.", "ince.", 1], ["Iya.", "Dayanır.", 1]],
			[["Uru tolu,", "Büyük taş", 1], ["ziri nema.", "az eder.", 1], ["Vasa.", "Acele etme.", 2]]],
		[[["Dela.", "Dinle.", 2], ["Tolu zab.", "Taş konuşur.", 1]], [["Zub ba", "Duvarlarımız", 2], ["uru.", "kalındı.", 1]],
			[["Halu nu,", "Kapısı yoksa", 3], ["zub nu.", "duvar da değildir.", 2]],
			[["Una tolu,", "Tek taş", 1], ["nu zub.", "duvar olmaz.", 2], ["Duva, iya.", "İkisi olur.", 1]],
			{"say": [["Numa zub su?", "Sana kim öğretti?", 3]], "choice": [
				{"text": "Kendi kendime öğrendim.", "trust": 1, "say": [["Nu.", "Olmaz.", 1], ["Tolu zab.", "Taş öğretmiş.", 1]]},
				{"text": "Yaşlı bir usta. Çok konuşmazdı.", "trust": 1, "say": [["Iya.", "Belli.", 1], ["Uru dela.", "Çok dinlemiş.", 2]]},
				{"text": "Şu sıra sen öğretiyorsun.", "trust": 2, "say": [["…Hm.", "…Hım.", 0], ["Iya.", "Olur.", 1]]}]}],
		[[["Su zubi", "Vuruşun", 2], ["zali.", "düzeldi.", 1]], [["Teru ba", "Toprağımız", 3], ["zerru.", "toz oldu.", 1]],
			[["Teru", "Toprak", 3], ["timu,", "verirdi,", 1], ["numa nu vire.", "adını sormazdı.", 3]],
			[["Una neva,", "Bir çırağım vardı,", 3], ["uru zab.", "hiç susmazdı.", 1], ["Zali.", "İyiydi.", 1]],
			{"say": [["Mora?", "Elin ağrıyor mu?", 3]], "choice": [
				{"text": "Biraz.", "trust": 1, "say": [["Ziri zubi.", "Az vur.", 2], ["Uru vasa.", "Çok dinlen.", 2]]},
				{"text": "Alıştım.", "trust": 0, "say": [["Nu.", "Alışma.", 1]]},
				{"text": "Ya seninki?", "trust": 2, "say": [["…Uru.", "…Çok.", 1], ["Nu zab ora.", "Kimse sormazdı.", 2]]}]}],
		[[["Neva mi", "Oğlum olsa", 3], ["su dela.", "sana verirdim, öğretirdin.", 2]],
			[["Zub su", "Duvarını", 2], ["mi dela.", "dinledim.", 2], ["Zali zab.", "İyi şeyler söylüyor.", 1]],
			[["Mi ziri zab.", "Ben az konuşurum.", 1], ["Su dela.", "Sen yine de duyuyorsun.", 2]],
			[["Halu su", "Kapının sesi", 3], ["zali.", "yerine geldi.", 1], ["Mi zub.", "Ben baktım.", 2]]]],
	"zab": [
		[[["…", "…", 0]], [["Zab nu.", "Söz yok.", 1]], [["Una, duva…", "Bir, iki…", 1], ["Tera nu.", "Üçüncü yok.", 1]], [["Numa?", "Ad?", 3]]],
		[[["Dela, dela.", "Dinliyorum.", 2]], [["Zab su", "Sizin dil", 1], ["uru.", "kalabalık.", 1]],
			[["Zab ziri,", "Söz kısa,", 1], ["dela uru.", "dinlemesi uzun.", 2]],
			[["Una tolu,", "Her taş", 1], ["una zab.", "bir söz.", 1], ["Uru tolu su.", "Sende çok taş var.", 1]],
			{"say": [["Numa su?", "Senin adın ne?", 3]], "choice": [
				{"text": "{ad}.", "trust": 2, "say": [["Zali numa.", "Güzel ad.", 3], ["Mi vire.", "Yazdım.", 1]]},
				{"text": "Önce sen söyle.", "trust": 1, "say": [["Zaleya.", "Zaleya.", 0], ["Ziri numa.", "Kısası bu.", 3]]},
				{"text": "(Omuz silk.)", "trust": 0, "say": [["Vasa.", "Beklerim.", 2]]}]}],
		[[["Una zab", "Bir kelimeni", 1], ["mi vire:", "öğrendim:", 1], ["çay.", "çay.", 0]], [["Lumi nu mora.", "Anı acı değildir.", 3], ["Mora", "Acı olan", 3], ["nu dela.", "dinlenmemesidir.", 2]],
			[["“Raf.”", "“Raf.”", 0], ["Zali zab.", "İyi kelime.", 1], ["Ziri zub.", "Küçük duvar.", 2]],
			[["Numa nu:", "Adı unuttuysan", 3], ["dela.", "sus, dinle.", 2], ["Vela.", "Gelir.", 2]],
			{"say": [["“Niye?”", "“Niye?”", 0], ["Una zab,", "Bir kelime,", 1], ["uru halu.", "çok kapı açıyor.", 3]], "choice": [
				{"text": "Niye bunu seçtin?", "trust": 2, "say": [["“Niye?”", "“Niye?”", 0], ["…Zali!", "…Güzel!", 1]]},
				{"text": "Bizde çocuklar en çok onu sorar.", "trust": 1, "say": [["Neva ba.", "Bizimkiler de.", 3]]}]}],
		[[["Zab ba", "Dilimiz", 2], ["una zuva.", "taşınabilen tek ev.", 2]],
			[["Mora zab", "Acı sözü", 3], ["ziri vire,", "azar azar al,", 1], ["uru dela.", "çok dinle.", 2]],
			[["Ziri neva,", "Küçük çocuk,", 3], ["uru numa.", "uzun ad.", 3], ["Mi.", "O bendim.", 1]],
			{"say": [["“Özlemek.”", "“Özlemek.”", 0], ["Zab ba nu.", "Bizde bu kelime yok.", 2]], "choice": [
				{"text": "Siz ne dersiniz?", "trust": 2, "say": [["Zuva dela.", "Evi dinlemek.", 2]]},
				{"text": "Keşke bizde de olmasaydı.", "trust": 1, "say": [["…", "…", 0], ["Iya.", "Evet.", 1]]}]}],
		[[["Su", "Sen", 1], ["zab ba.", "bizim sözümüzsün.", 2]],
			[["Una lumi", "Bir anı da", 3], ["su timu.", "sen ver.", 1], ["Mi vire.", "Yazayım.", 1]],
			[["Oru luma nu,", "Uykumda", 3], ["zab su", "senin dilinle", 1], ["mi zab.", "konuşmuşum.", 1]],
			[["Una zab", "Sana bir kelime", 1], ["mi timu:", "veriyorum:", 1], ["zuva.", "ev.", 2]]]],
}

## Something new in the station makes one of them say something about it, once.
## `when` holds conditions like the story's (StoryData.is_true). It may name its
## own place and gesture ("stage", "act").
const REMARKS := [
	{"id": "r_depo", "who": "zub", "when": [["room", "depo", 1]], "note": "Ubzum deponun raflarını tek tek itti. Hiçbiri oynamadı.",
		"say": [["Ziri zub,", "Küçük duvar,", 2], ["uru vire.", "çok taşır.", 1]]},
	{"id": "r_yatak", "who": "zab", "when": [["room", "yatak", 1]], "note": "Zaleya yatağın kenarına oturdu. Ayakları yere değmedi.",
		"say": [["Ziri zuva.", "Küçük ev.", 2], ["Nu zab.", "Hiç ses yok.", 1], ["Zali.", "Güzel.", 1]]},
	{"id": "r_sera", "who": "zib", "when": [["room", "sera", 1]], "note": "Ziravi bir yaprağı iki parmağıyla tuttu, uzun süre bırakmadı.",
		"say": [["Teru.", "Toprak.", 3], ["…Ziri. Uru.", "…Bir avuç. Çok yeter.", 1]]},
	{"id": "r_lab", "who": "zab", "when": [["room", "lab", 1]], "note": "Zaleya elini okuyucunun ışığına tuttu. Parmakları saydam göründü.",
		"say": [["Luma", "Işık", 2], ["dela.", "dinliyor.", 2], ["Iya, zali.", "Evet, böyle iyi.", 1]]},
	{"id": "r_kubbe", "who": "zib", "when": [["room", "kubbe", 1]], "note": "Ziravi kubbenin altında başını geriye attı. Az kalsın sırtına değecekti.",
		"say": [["Oru ba.", "Bizim gökyüzü.", 3], ["Una luma…", "Şu ışık…", 2], ["Nu. Nu.", "Yok. O değil.", 1]]},
	{"id": "r_dron", "who": "zub", "when": [["room", "dron", 1]], "note": "Dron Ubzum'un omzuna kondu. İkisi de bir süre kımıldamadı.",
		"say": [["Ziri neva.", "Küçük çocuk.", 3], ["Uru zib,", "Çok yol,", 1], ["ziri zab.", "az laf.", 1]]},
	{"id": "r_iki_dron", "who": "zib", "when": [["flag", "drone_two", 1], ["room", "dron", 1]], "note": "İki dron kapıda burun buruna geldi. Ziravi aralarından hiç bozuntuya vermeden geçti.",
		"say": [["Duva neva,", "İki çocuk,", 3], ["una halu.", "tek kapı.", 3], ["Zuva ba.", "Bizim ev gibi.", 2]]},
	{"id": "r_cark", "who": "zib", "when": [["tool", "polisher", 1]], "note": "Ziravi parlattığım taşta kendini gördü. Başını çevirip öbür yanına da baktı.",
		"say": [["Zali.", "Güzel.", 1], ["…Tolu.", "…Taş diyorum.", 1]]},
	{"id": "r_terazi", "who": "zib", "when": [["tool", "scale", 1]], "note": "Ziravi teraziye parmağının ucuyla bastı. Kimse bakmıyor sandı.",
		"say": [["Uru zab nu,", "Uzun lafa gerek yok,", 1], ["una nema.", "ağırlık tek.", 1]]},
	{"id": "r_kusursuz", "who": "zub", "when": [["stat", "perfect", 40]], "note": "Ubzum tepsideki taşları tek tek ışığa tuttu.",
		"say": [["Nu zubi.", "Kırık yok.", 2], ["Su dela,", "Dinlemişsin,", 2], ["iya.", "belli.", 1]]},
	{"id": "r_cok_tas", "who": "zub", "when": [["stat", "cracked", 220]], "note": "Ubzum yerdeki kırıntıya basmamak için ayaklarını kaldıra kaldıra yürüdü.",
		"say": [["Uru tolu.", "Çok taş.", 1], ["Su una.", "Sen teksin.", 1], ["Vasa ziri.", "Biraz dinlen.", 2]]},
	{"id": "r_siparis", "who": "zib", "when": [["stat", "orders", 12]], "note": "Ziravi eski sipariş kâğıtlarını katlayıp cebine koydu. Atmıyormuş.",
		"say": [["Zab timu,", "Söz verdin,", 1], ["zab vire.", "sözünü tuttun.", 1], ["Uru nema.", "Bu pahalı bir şeydir.", 1]]},
	{"id": "r_anilar", "who": "zab", "when": [["memory_given", "", 4]], "note": "Zaleya defterinden bir sayfa gösterdi. Geri verdiğim her anıya bir çizgi çekmiş.",
		"say": [["Uru lumi", "Çok anı", 3], ["su timu.", "geri verdin.", 1], ["Tavu.", "Sağ ol.", 2]]},
	{"id": "r_eklips", "who": "zab", "level": 2, "when": [["visit", "cocuk", 1]], "stage": "sign", "act": "count", "note": "Zaleya pencerelerin üstündeki adı heceledi. Tutulma demek, dedim. Işığın önünden bir gölge geçer, sonra gider.",
		"say": [["“Eklips.”", "“Eklips.”", 0], ["Uru vasa,", "Çok beklersin,", 2], ["luma vela.", "ışık gelir.", 2]]},
	{"id": "r_yirmi", "who": "zab", "level": 3, "when": [["visit", "sofra", 1]], "note": "Zaleya parmaklarıyla bir şey saydı, başını salladı, baştan saydı.",
		"say": [["On dokuz.", "On dokuz.", 0], ["…Nu.", "…Hayır.", 1], ["Su vela:", "Sen geldin:", 2], ["yirmi.", "yirmi.", 0]]},
]

## What the player notes when somebody drops by, by trust level.
const ARRIVALS := {
	"zib": [["Uzun olan yine eşikte durdu. Bu kez daha kısa.", "Kapıdan önce başı girdi, sonra kendisi.", "Uzun olan geldi. Ayak sesi yok."],
		["Ziravi geldi. Pelerininde kuşağın tozu vardı.", "Ziravi. Raflara bakıp geçti, bana bakıp durdu.", "Ziravi terminaldeki fiyatlara bir göz attı. Beğenmedi."],
		["Ziravi kapıyı çalmadan önce bir melodi mırıldandı. Duydum.", "Ziravi bugün acele etmiyor.", "Ziravi pencereden kendi gemisine baktı, sonra bana döndü."],
		["Ziravi içeri girince pelerinini gevşetti.", "Ziravi. Artık kapıda beklemiyor.", "Ziravi selamı benden önce verdi. İlk kez."],
		["Ziravi geldi. Kapıyı açarken gülümsediğimi fark ettim.", "Ziravi'yi kapıya vuruşundan tanıyorum artık.", "Ziravi içeri girdi, konuşmadan en rahat köşeyi buldu."]],
	"zub": [["İri olan geldi. Yer hafifçe titredi.", "İri konuk önce kapının eşiğini yokladı.", "İri olan girerken başını eğdi. Kapı ona göre değil."],
		["Ubzum. Elinde bir şey yoktu, aletlere bakıyordu.", "Ubzum geldi, tavana baktı, başını salladı.", "Ubzum yerde bir vida buldu, avucuma koydu."],
		["Ubzum gelirken menteşeyi elledi. Bir daha gıcırdamadı.", "Ubzum. Bugün sakalı tozlu.", "Ubzum tezgâhın bacağını itti. Sallanmadı. Memnun oldu."],
		["Ubzum yanımda durdu, bir süre hiç konuşmadı. Rahatsız olmadım.", "Ubzum geldi. Çekiç yerinde mi diye baktı.", "Ubzum'un adımları artık yeri titretmiyor. Ya da ben alıştım."],
		["Ubzum elini omzuma koydu. Ağırdı, iyi geldi.", "Ubzum gevşek bir vida aradı. Bulamadı. Yine de aradı."]],
	"zab": [["Küçük olan kapının kenarından baktı.", "Kocaman gözler, kapı aralığında.", "Küçük olan parmak uçlarında içeri girdi."],
		["Zaleya geldi. Dizisinde yeni bir taş vardı.", "Zaleya. Duvardaki yazıları okumaya çalışıyor.", "Zaleya tepsideki taşları saydı. Bir daha saydı."],
		["Zaleya defterimi istedi. Bir harfimi düzeltti.", "Zaleya yürürken taşları şıkırdıyor.", "Zaleya kendi defterini gösterdi. Her sayfada tek kelime var."],
		["Zaleya bugün iki yeni kelime sordu: ‘raf’ ve ‘niye’.", "Zaleya geldi. Beni görünce taş dizisini çevirdi.", "Zaleya ‘günaydın’ dedi. Burada sabah var mı, ikimiz de bilmiyoruz."],
		["Zaleya adımı söyledi. İlk seferde, doğru.", "Zaleya bana bir sayfa ayırmış. Üç kelime yazmış, üçüncüsünü söylemedi."]],
}


static func who(id: String) -> Dictionary:
	return PEOPLE[id]


## What this visitor has to say when they drop by: {"note", "say", "choice"?, "stage"?, "act"?}.
## Something new in the station comes first, then what was not heard yet.
## `plain` leaves the questions out (the player has something else to answer).
static func next_talk(state: GameState, id: String, rng: RandomNumberGenerator, plain := false) -> Dictionary:
	var lv := state.trust_level(id)
	for r: Dictionary in REMARKS:
		if r["who"] == id and lv >= int(r.get("level", 1)) and not r["id"] in state.said \
				and (r["when"] as Array).all(func(c: Array) -> bool: return StoryData.is_true(c, state)):
			state.said.append(r["id"])
			return r.duplicate()
	var out := {"note": _fresh(state, "in_%s_%d_" % [id, lv], ARRIVALS[id][lv], rng)}
	out.merge(next_line(state, id, rng, plain))
	return out


## One more line in the same visit: {"say", "choice"?}.
static func next_line(state: GameState, id: String, rng: RandomNumberGenerator, plain := false) -> Dictionary:
	var lv := state.trust_level(id)
	var t: Variant = _fresh(state, "%s_%d_" % [id, lv], TALK[id][lv], rng, plain)
	return (t as Dictionary).duplicate() if t is Dictionary else {"say": t}


## A piece of `pool` not said yet; when all of them were, they start over (the
## last one said does not come again right away).
static func _fresh(state: GameState, key: String, pool: Array, rng: RandomNumberGenerator, plain := false) -> Variant:
	var all := range(pool.size()).filter(func(i: int) -> bool: return not (plain and pool[i] is Dictionary))
	var left := all.filter(func(i: int) -> bool: return not key + str(i) in state.said)
	if left.is_empty():
		var last := ""
		for k in state.said:
			if k.begins_with(key):
				last = k
		state.said.assign(state.said.filter(func(k: String) -> bool: return not k.begins_with(key)))
		left = all.filter(func(i: int) -> bool: return key + str(i) != last)
	var i: int = left[rng.randi_range(0, left.size() - 1)]
	state.said.append(key + str(i))
	return pool[i]
