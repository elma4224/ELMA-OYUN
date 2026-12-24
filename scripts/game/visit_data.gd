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
## "{ad}" in a text or a line is the player's own name.
## `act` is the visitor's gesture: look, count, wrap, nod, listen, sit, point.
## A scene may name its place ("stage": door, bench, window, table, sign) and what the
## visitors carry in ("hold": bundle, stone; the hammer is the player's, taken at the bench).

const PEOPLE := {
	"zib": {"name": "Ziravi", "folk": "Zib", "trade": "yolcu, tüccar", "colour": Color("9a7fc4")},
	"zub": {"name": "Ubzum", "folk": "Zub", "trade": "taş ustası", "colour": Color("8570ab")},
	"zab": {"name": "Zaleya", "folk": "Zab", "trade": "söz bekçisi", "colour": Color("b195d6")},
}

const SCENES := {
	# --- chapter 2
	"kapida": {"who": ["zib"], "steps": [
		{"note": "Kapı açıldı, eşikte biri duruyor. İçeri girmeden önce uzun uzun baktı."},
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
		{"note": "Bu gelen o kadar iri ki kapıdan yan dönerek geçti."},
		{"who": "zub", "act": "weigh", "note": "Tezgâha geldi. Çekicimi istedi, eline alıp tarttı."},
		{"who": "zub", "act": "point", "say": [["Uru.", "Ağır.", 1]]},
		{"who": "zub", "act": "look", "say": [["Zub ba", "Bizim ustalar", 3], ["ziri,", "hafif vurur,", 1], ["uru dela.", "taşı uzun uzun dinler.", 2]]},
		{"choice": [
			{"text": "Göster, nasıl tutulur?", "trust": 2, "hand": "give", "say": [["Iya.", "Olur.", 1], ["Dela.", "Dinle.", 2]]},
			{"text": "Ben böyle alıştım.", "trust": 0, "say": [["Nu.", "Hayır.", 1]]},
			{"text": "Çay ister misin?", "trust": 1, "say": [["Sela?", "Su mu?", 2]]}]},
		{"note": "Giderken çekici sapı bana dönük uzattı."}]},
	# --- chapter 3
	"dinle": {"who": ["zab"], "stage": "bench", "hold": {"zab": "bundle"}, "steps": [
		{"note": "Bu kez en küçükleri geldi. Elinde tanıdık bir bez vardı."},
		{"note": "Bezi tezgâhta açtı. İçinden götürdükleri taş çıktı."},
		{"who": "zab", "act": "listen", "say": [["Tolu", "Bu taş", 1], ["nu tolu.", "bildiğin taşlardan değil.", 1]]},
		{"who": "zab", "act": "point", "say": [["Dela.", "Dinle.", 2], ["Nu zubi.", "Kırma.", 2]]},
		{"note": "Pirinçten iki dişli bir çatal uzattı. Dişler taşa değince uğultu değişti."},
		{"choice": [
			{"text": "Bunu bana mı veriyorsun?", "trust": 1, "hand": "give", "say": [["Timu.", "Veriyorum.", 1], ["Vasa.", "Bekliyorum.", 2]]},
			{"text": "(Çatalı iki elinle al.)", "trust": 2, "hand": "both", "say": [["Tavu.", "Teşekkür.", 2]]}]},
		{"give": {"tool": "fork", "memory_geode": "su_canlari"}}]},
	"cumle": {"who": ["zib", "zab"], "stage": "door", "steps": [
		{"note": "İki kişi geldiler. Tepsiye hiç bakmadılar, gözleri bendeydi."},
		{"who": "zib", "act": "point", "say": [["Su", "Sen", 1], ["tolu ba", "taşlarımızı", 2], ["zubira.", "kırıyorsun.", 2]]},
		{"who": "zab", "act": "nod", "say": [["Nu mora su.", "Sana kızgın değiliz.", 2], ["Su nu dela.", "Ama sormadın.", 2]]},
		{"choice": [
			{"text": "Bilmiyordum.", "trust": 3, "say": [["Iya.", "Evet.", 1], ["Nu dela, nu zab.", "Dinlemedin, biz de söylemedik.", 2]]},
			{"text": "Kırmayı bırakayım mı?", "trust": 2, "say": [["Nu.", "Hayır.", 1], ["Dela, zubi.", "Önce dinle, sonra vur.", 2]]},
			{"text": "Bunlar sadece taş.", "trust": -1, "say": [["Nu tolu.", "Değil.", 1], ["Zuva.", "Evimizdi.", 2]]}]},
		{"who": "zab", "act": "look", "say": [["Lumi", "İçlerinde anı var,", 3], ["uru, uru.", "hem de çok.", 1], ["Oru zuva ba.", "Evimiz gökte kaldı.", 3]]}]},
	# --- chapter 4
	"kapilar": {"who": ["zub"], "stage": "window", "steps": [
		{"note": "Ubzum tek başına geldi. Çekici sormadı."},
		{"note": "Pencerenin önünde durdu. Duvarın ek yerini bulup parmağını üstünde gezdirdi."},
		{"who": "zub", "act": "point", "say": [["Halu ba", "Kapılarımız", 3], ["uru.", "çoktu.", 1], ["Halu nu.", "Hiçbiri kalmadı.", 3]]},
		{"who": "zub", "act": "look", "say": [["Ora vela.", "Onlar geldi.", 2], ["Ora", "Onlar", 2], ["…", "…", 9]]},
		{"note": "Çevirmen o kelimeyi çevirmedi. Bozulduğunu sanmıyorum, söylemek istemedi galiba."},
		{"choice": [
			{"text": "Adlarını söylemek zorunda değilsin.", "trust": 3, "say": [["Tavu.", "Sağ ol.", 2]]},
			{"text": "Kimdi onlar?", "trust": 0, "say": [["Numa nu.", "Adları yok.", 3], ["Numa zuva ba.", "Onların adını evde bıraktık.", 3]]},
			{"text": "(Hiçbir şey söyleme, yanında dur.)", "trust": 3, "say": [["Iya.", "Evet.", 1]]}]},
		{"who": "zub", "act": "nod", "say": [["Zub mi", "Ben duvar ustasıyım", 2], ["halu timu.", "ama sana kapı yapacağım.", 3]]}]},
	"cocuk": {"who": ["zab"], "stage": "window", "hold": {"zab": "stone"}, "steps": [
		{"note": "Zaleya bu kez yalnız geldi."},
		{"note": "Pencereden Zuva'nın kalanına baktı. Avucunda küçük bir taş ısıtıyordu."},
		{"who": "zab", "act": "listen", "say": [["Neva mi.", "Çocuktum.", 3], ["Numa ba", "Adlarımız", 3], ["tolu.", "taşta yazılı.", 1]]},
		{"who": "zab", "act": "point", "say": [["On dokuz.", "On dokuz.", 0]]},
		{"note": "Bu kelimeyi bizim dilimizde söyledi. Belli ki çalışmış."},
		{"choice": [
			{"text": "Bulursam sana getiririm.", "trust": 3, "say": [["Vasa.", "Beklerim.", 2]]},
			{"text": "On dokuz kişiden kaçı burada?", "trust": 1, "say": [["Tera.", "Üç.", 1]]}]}]},
	# --- chapter 5
	"sofra": {"who": ["zib", "zub", "zab"], "stage": "table", "steps": [
		{"note": "Üçü birden geldi. Ellerinde bir şey vardı."},
		{"note": "Yuvarlak, ortası çukur bir ekmek getirmişler. Sandığın başına oturduk."},
		{"who": "zub", "act": "sit", "say": [["Una tolu.", "Tek taşta pişti.", 1], ["Vire.", "Al.", 1]]},
		{"who": "zib", "act": "sit", "say": [["Sela luma!", "Işıklı su!", 2], ["Zali.", "Güzel.", 1]]},
		{"note": "Çaya 'ışıklı su' diyorlar. Düzeltmedim."},
		{"choice": [
			{"text": "Bir bardak daha?", "trust": 2, "hand": "give", "say": [["Iya, iya.", "Olur, olur.", 1]]},
			{"text": "Bu ekmeğin şekli nereden geliyor?", "trust": 3, "say": [["Zuva ba.", "Bizim evden.", 2]]}]},
		{"who": "zab", "act": "nod", "say": [["Numa su", "Senin adın da", 3], ["una tolu:", "bir taşta artık:", 1], ["{ad}.", "{ad}.", 0]]}]},
	# --- chapter 6
	"sokaklar": {"who": ["zib"], "stage": "window", "steps": [
		{"note": "Ziravi kuşağın haritasını görmek istedi. Kâğıdı pencereye dayadım."},
		{"note": "‘Kehribar Kıyı’ yazdığım yere parmağını koydu, bir süre öyle kaldı."},
		{"who": "zib", "act": "look", "say": [["Nu numa.", "Adı bu değil.", 3], ["Sela Halu.", "Su Kapısı.", 3]]},
		{"who": "zib", "act": "count", "say": [["Una zib,", "Bir yol vardı,", 1], ["duva zub,", "iki yanı duvar,", 2], ["uru neva.", "içi çocuk dolu.", 3]]},
		{"note": "Taş yığını sandığım yer bir mahalleymiş."},
		{"choice": [
			{"text": "Sen söyle, ben öyle yazayım.", "trust": 3, "hand": "give", "say": [["Iya.", "Olur.", 1], ["Zib ba,", "Yol bizimdi,", 2], ["numa ba.", "adını da biz koymuştuk.", 3]]},
			{"text": "Sormadan ad takmışım. Kusura bakma.", "trust": 3, "say": [["Su nu ora.", "Onlara benzemiyorsun.", 2], ["Su dela.", "Sen dinliyorsun.", 2]]},
			{"text": "Haritada böyle kalsın, daha kolay.", "trust": -1, "say": [["Iya.", "Evet.", 1], ["Ora zab.", "Onlar da öyle derdi.", 2]]}]},
		{"note": "Kalemi aldı, dört bölgenin yanına dört ad yazdı. Onları silmeyeceğim."}]},
	"makine": {"who": ["zub"], "stage": "bench", "steps": [
		{"note": "Ubzum gelir gelmez lazere baktı."},
		{"note": "Elini uzattı, dokunmadan geri çekti."},
		{"who": "zub", "act": "point", "say": [["Zubi, zubi.", "Kırıyor, kırıyor.", 2], ["Nu dela.", "Hiç dinlemiyor.", 2]]},
		{"who": "zub", "act": "look", "say": [["Teru ba", "Toprağımızı", 3], ["ora", "onlar da", 2], ["una luma", "böyle bir ışıkla", 2], ["zubi.", "kırdı.", 2]]},
		{"note": "Bir süre konuşmadık, makine vınlayıp durdu."},
		{"choice": [
			{"text": "Uğuldayan taşa hiç değmeyecek. Söz.", "trust": 3, "hand": "both", "say": [["Zab?", "Söz mü?", 1], ["…Iya. Zab.", "…Peki. Söz.", 1]]},
			{"text": "İstersen fişini çekerim.", "trust": 2, "say": [["Nu.", "Yok.", 1], ["Una zubi,", "O kırsın,", 2], ["su dela.", "sen dinle.", 2]]},
			{"text": "Bu yalnızca bir makine.", "trust": -1, "say": [["Iya.", "Evet.", 1], ["Ora zab.", "Onlar da öyle derdi.", 2]]}]},
		{"note": "Cebinden tebeşir çıkardı, makinenin ayağına küçük bir kulak çizdi."}]},
	"kapi": {"who": ["zib", "zub", "zab"], "stage": "door", "steps": [
		{"note": "Kapı hazır. Üç taşı yuvasına oturtunca hafif bir uğultu başladı."},
		{"who": "zub", "act": "point", "say": [["Halu.", "Kapı bu.", 3], ["Zuva su.", "Senin evine açılıyor.", 2]]},
		{"who": "zab", "act": "nod", "say": [["Lumi timu.", "Anılarımızı veriyoruz.", 3], ["Vire, fera.", "Al, git.", 2], ["Zab ba", "Anlattıklarımızı da", 2], ["vire.", "götür.", 1]]},
		{"who": "zib", "act": "look", "say": [["{ad}.", "{ad}.", 0], ["Vasa?", "Ya da kalır mısın?", 2]]},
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
				{"text": "Evet. Bir ben kaldım.", "trust": 1, "say": [["Mi una.", "Ben de yalnızdım.", 1]]},
				{"text": "Şu anda değilim.", "trust": 2, "say": [["…Iya.", "…Doğru.", 1]]},
				{"text": "(Cevap verme.)", "trust": 0, "say": [["Zab nu.", "Peki, sormadım.", 1]]}]}],
		[[["Zib uru.", "Yol uzun.", 1], ["Vasa ziri.", "Biraz dinleneyim.", 2]], [["Halu ba", "Kapımız", 3], ["zali.", "güzeldi.", 1]],
			[["Zerru timu,", "Zerre verirsin,", 1], ["zerru vire.", "yine alırsın.", 1], ["Zab timu,", "Söz verirsen", 1], ["una vire.", "bir hakkın var.", 1]],
			[["Una zib,", "Bir yol vardı,", 1], ["nu fera,", "kimse gitmedi,", 2], ["nu zib.", "artık yok.", 1]],
			[["Nema nu:", "Satılık değil:", 1], ["lumi.", "anılar.", 3], ["Tolu, iya.", "Taş, olur.", 1]]],
		[[["Mi vela,", "Gelirken", 2], ["su dela.", "seni düşündüm.", 2]], [["Uru mora,", "Zor günlerdi,", 3], ["uru zib.", "çok yol gittik.", 1]],
			[["Halu nu,", "Kapı artık yok,", 3], ["zab ba.", "hâlâ lafını ediyoruz.", 2]],
			[["Una halu", "Bir kapı", 3], ["vasa,", "beni bekleyince", 2], ["zib ziri.", "yol kısa geldi.", 1]],
			[["{ad}!", "{ad}!", 0], ["Mi vela.", "Ben geldim.", 2]],
			{"say": [["Zuva su?", "Senin evin nerede?", 2], ["Uru zib?", "Uzak mı?", 1]], "choice": [
				{"text": "Uzak. Suyu bol, mavi bir yer.", "trust": 1, "say": [["Uru sela…", "Suyu bol…", 2], ["Zali.", "Güzel olmalı.", 1]]},
				{"text": "Şu sıra burası.", "trust": 2, "say": [["Iya.", "Evet.", 1], ["Zuva nu una.", "Benimki de bir tane değil.", 2]]},
				{"text": "Yolunu unuttum sanırım.", "trust": 1, "say": [["Nu.", "Unutmazsın.", 1], ["Zib vasa.", "Yol yerinde duruyor.", 2]]}]}],
		[[["Zuva mi", "Benim evim", 2], ["zib.", "yollar.", 1], ["Duva zuva:", "İkinci evim", 2], ["su.", "burası.", 1]],
			[["Uru halu,", "Çok kapı gördüm,", 3], ["una halu", "beni bekleyen", 3], ["vasa.", "bir bu var.", 2]],
			[["Sela luma?", "Çay var mı?", 2], ["Nema?", "Kaça?", 1], ["…Nu, nu.", "…Şaka, şaka.", 1]],
			[["{ad},", "{ad},", 0], ["halu su", "senin kapın", 3], ["uru.", "geniş.", 1]],
			[["Zuva su", "Evine", 2], ["fera?", "gidecek misin?", 2], ["Nu zab.", "Söyleme.", 1], ["Mi nu dela.", "Duymamış olayım.", 2]]]],
	"zub": [
		[[["Uru zubi.", "Sert vuruyorsun.", 2]], [["Nu.", "Olmamış.", 1]], [["Tolu dela.", "Taş seni duyuyor.", 2]], [["Hm.", "Hım.", 0], ["Zub.", "Duvar.", 2]]],
		[[["Tolu zali.", "Taş iyi.", 1], ["Zubi nu zali.", "Vuruş iyi değil.", 2]], [["Iya.", "Oldu.", 1]],
			[["Una zubi,", "Bir kere vur,", 2], ["tera dela.", "üç kere dinle.", 2]],
			[["Zub su", "Duvarın", 2], ["ziri.", "ince.", 1], ["Iya.", "Dayanır.", 1]],
			[["Uru tolu,", "Büyük taş", 1], ["ziri nema.", "az para eder.", 1], ["Vasa.", "Acele etme.", 2]]],
		[[["Dela.", "Dinle.", 2], ["Tolu zab.", "Taş bir şey diyor.", 1]], [["Zub ba", "Duvarlarımız", 2], ["uru.", "kalındı.", 1]],
			[["Halu nu,", "Kapısı yoksa", 3], ["zub nu.", "ben ona duvar demem.", 2]],
			[["Una tolu,", "Tek taştan", 1], ["nu zub.", "duvar olmaz.", 2], ["Duva, iya.", "İki taşla olur.", 1]],
			{"say": [["Numa zub su?", "Sana kim öğretti?", 3]], "choice": [
				{"text": "Kendi kendime öğrendim.", "trust": 1, "say": [["Nu.", "Olmaz.", 1], ["Tolu zab.", "Taş öğretmiş.", 1]]},
				{"text": "Yaşlı bir usta. Çok konuşmazdı.", "trust": 1, "say": [["Iya.", "Belli.", 1], ["Uru dela.", "Çok dinlemiş.", 2]]},
				{"text": "Şu sıra sen öğretiyorsun.", "trust": 2, "say": [["…Hm.", "…Hım.", 0], ["Iya.", "Olur.", 1]]}]}],
		[[["Su zubi", "Vuruşun", 2], ["zali.", "düzeldi.", 1]], [["Teru ba", "Toprağımız", 3], ["zerru.", "toz oldu.", 1]],
			[["Teru", "Toprak", 3], ["timu,", "herkese yeterdi,", 1], ["numa nu vire.", "kimsenin adı sorulmazdı.", 3]],
			[["Una neva,", "Bir çırağım vardı,", 3], ["uru zab.", "hiç susmazdı.", 1], ["Zali.", "İyiydi.", 1]],
			[["{ad},", "{ad},", 0], ["ziri vasa.", "biraz dur.", 2], ["Tolu nu fera.", "Taş kaçmaz.", 2]],
			{"say": [["Mora?", "Elin ağrıyor mu?", 3]], "choice": [
				{"text": "Biraz.", "trust": 1, "say": [["Ziri zubi.", "Az vur.", 2], ["Uru vasa.", "Bol bol dinlen.", 2]]},
				{"text": "Alıştım.", "trust": 0, "say": [["Nu.", "Alışma.", 1]]},
				{"text": "Ya seninki?", "trust": 2, "say": [["…Uru.", "…Çok.", 1], ["Nu zab ora.", "Kimse sormazdı.", 2]]}]}],
		[[["Neva mi", "Oğlum olsa", 3], ["su dela.", "sana verirdim, öğretirdin.", 2]],
			[["Zub su", "Duvarını", 2], ["mi dela.", "dinledim.", 2], ["Zali zab.", "Sesi iyi geliyor.", 1]],
			[["Mi ziri zab.", "Ben az konuşurum.", 1], ["Su dela.", "Sen yine de anlıyorsun.", 2]],
			[["{ad}", "{ad}", 0], ["zub ba.", "bizim duvardan.", 2]],
			[["Halu su", "Kapının sesi", 3], ["zali.", "düzeldi.", 1], ["Mi zub.", "Ben baktım.", 2]]]],
	"zab": [
		[[["…", "…", 0]], [["Zab nu.", "Söz yok.", 1]], [["Una, duva…", "Bir, iki…", 1], ["Tera nu.", "Üçüncü yok.", 1]], [["Numa?", "Ad?", 3]]],
		[[["Dela, dela.", "Dinliyorum.", 2]], [["Zab su", "Sizin dil", 1], ["uru.", "kalabalık.", 1]],
			[["Zab ziri,", "Az konuştun,", 1], ["dela uru.", "ben çok dinledim.", 2]],
			[["Una tolu,", "Her taşta", 1], ["una zab.", "bir söz var.", 1], ["Uru tolu su.", "Sende çok taş var.", 1]],
			{"say": [["Numa su?", "Senin adın ne?", 3]], "choice": [
				{"text": "{ad}.", "trust": 2, "say": [["Zali numa.", "Güzel ad.", 3], ["Mi vire.", "Yazdım.", 1]]},
				{"text": "Önce sen söyle.", "trust": 1, "say": [["Zaleya.", "Zaleya.", 0], ["Ziri numa.", "Kısası bu.", 3]]},
				{"text": "(Omuz silk.)", "trust": 0, "say": [["Vasa.", "Beklerim.", 2]]}]}],
		[[["Una zab", "Bir kelimeni", 1], ["mi vire:", "öğrendim:", 1], ["çay.", "çay.", 0]], [["Lumi nu mora.", "Anılar beni üzmüyor.", 3], ["Mora", "Üzülürüm", 3], ["nu dela.", "dinlemezsen.", 2]],
			[["“Raf.”", "“Raf.”", 0], ["Zali zab.", "İyi kelime.", 1], ["Ziri zub.", "Küçük duvar.", 2]],
			[["{ad}.", "{ad}.", 0], ["Iya?", "Doğru mu?", 1], ["…{ad}.", "…{ad}.", 0]],
			[["Numa nu:", "Adı unuttuysan", 3], ["dela.", "biraz sus, dinle.", 2], ["Vela.", "Aklına gelir.", 2]],
			{"say": [["“Niye?”", "“Niye?”", 0], ["Una zab,", "Bu kelimeyle", 1], ["uru halu.", "çok kapı açtım.", 3]], "choice": [
				{"text": "Niye bunu seçtin?", "trust": 2, "say": [["“Niye?”", "“Niye?”", 0], ["…Zali!", "…Güzel!", 1]]},
				{"text": "Bizde çocuklar en çok onu sorar.", "trust": 1, "say": [["Neva ba.", "Bizimkiler de.", 3]]}]}],
		[[["Zab ba", "Dilimizi konuşunca", 2], ["una zuva.", "evde gibi oluyorum.", 2]],
			[["Mora zab", "Acı şeyleri", 3], ["ziri vire,", "azar azar anlatıyorum,", 1], ["uru dela.", "dinlemen yeter.", 2]],
			[["Ziri neva,", "Sınıfın en küçüğüydü,", 3], ["uru numa.", "adı da en uzunu.", 3], ["Mi.", "O bendim.", 1]],
			{"say": [["“Özlemek.”", "“Özlemek.”", 0], ["Zab ba nu.", "Bizde bu kelime yok.", 2]], "choice": [
				{"text": "Siz ne dersiniz?", "trust": 2, "say": [["Zuva dela.", "Evi dinlemek.", 2]]},
				{"text": "Keşke bizde de olmasaydı.", "trust": 1, "say": [["…", "…", 0], ["Iya.", "Evet.", 1]]}]}],
		[[["Su", "Sen artık", 1], ["zab ba.", "bizdensin.", 2]],
			[["Una lumi", "Bir anı da", 3], ["su timu.", "sen anlat.", 1], ["Mi vire.", "Yazayım.", 1]],
			[["{ad},", "{ad},", 0], ["una zab", "bir kelime", 1], ["timu.", "ver.", 1], ["Zab su.", "Senin dilinden.", 1]],
			[["Oru luma nu,", "Uykumda", 3], ["zab su", "senin dilinle", 1], ["mi zab.", "konuşmuşum.", 1]],
			[["Una zab", "Sana bir kelime", 1], ["mi timu:", "veriyorum:", 1], ["zuva.", "ev.", 2]]]],
}

## Something new in the station makes one of them say something about it, once.
## `when` holds conditions like the story's (StoryData.is_true). It may name its
## own place and gesture ("stage", "act").
const REMARKS := [
	{"id": "r_depo", "who": "zub", "when": [["room", "depo", 1]], "note": "Ubzum deponun raflarını tek tek itti. Hiçbiri oynamadı.",
		"say": [["Ziri zub,", "İnce duvar", 2], ["uru vire.", "ama çok taşıyor.", 1]]},
	{"id": "r_yatak", "who": "zab", "when": [["room", "yatak", 1]], "note": "Zaleya yatağın kenarına oturdu. Ayakları yere değmedi.",
		"say": [["Ziri zuva.", "Küçük ev.", 2], ["Nu zab.", "Hiç ses yok.", 1], ["Zali.", "Güzel.", 1]]},
	{"id": "r_sera", "who": "zib", "when": [["room", "sera", 1]], "note": "Ziravi bir yaprağı iki parmağıyla tuttu, uzun süre bırakmadı.",
		"say": [["Teru.", "Toprak.", 3], ["…Ziri. Uru.", "…Bir avuç. Yeter de artar.", 1]]},
	{"id": "r_lab", "who": "zab", "when": [["room", "lab", 1]], "note": "Zaleya elini okuyucunun ışığına tuttu. Parmakları saydam göründü.",
		"say": [["Luma", "Işık", 2], ["dela.", "dinliyor.", 2], ["Iya, zali.", "Evet, böyle iyi.", 1]]},
	{"id": "r_kubbe", "who": "zib", "when": [["room", "kubbe", 1]], "note": "Ziravi kubbenin altında başını geriye attı. Az kalsın sırtına değecekti.",
		"say": [["Oru ba.", "Bizim gökyüzü.", 3], ["Una luma…", "Şu ışık…", 2], ["Nu. Nu.", "Yok. O değil.", 1]]},
	{"id": "r_dron", "who": "zub", "when": [["room", "dron", 1]], "note": "Dron Ubzum'un omzuna kondu. İkisi de bir süre kımıldamadı.",
		"say": [["Ziri neva.", "Küçük bir çocuk gibi.", 3], ["Uru zib,", "Çok geziyor,", 1], ["ziri zab.", "az konuşuyor.", 1]]},
	{"id": "r_iki_dron", "who": "zib", "when": [["flag", "drone_two", 1], ["room", "dron", 1]], "note": "İki dron kapıda burun buruna geldi. Ziravi aralarından hiç bozuntuya vermeden geçti.",
		"say": [["Duva neva,", "İki çocuk,", 3], ["una halu.", "tek kapı.", 3], ["Zuva ba.", "Bizim ev gibi.", 2]]},
	{"id": "r_cark", "who": "zib", "when": [["tool", "polisher", 1]], "note": "Ziravi parlattığım taşta kendini gördü. Başını çevirip öbür yanına da baktı.",
		"say": [["Zali.", "Güzel.", 1], ["…Tolu.", "…Taş diyorum.", 1]]},
	{"id": "r_terazi", "who": "zib", "when": [["tool", "scale", 1]], "note": "Ziravi teraziye parmağının ucuyla bastı. Kimse bakmıyor sandı.",
		"say": [["Uru zab nu,", "Uzun lafa gerek yok,", 1], ["una nema.", "tartar anlaşırız.", 1]]},
	{"id": "r_kusursuz", "who": "zub", "when": [["stat", "perfect", 40]], "note": "Ubzum tepsideki taşları tek tek ışığa tuttu.",
		"say": [["Nu zubi.", "Kırık yok.", 2], ["Su dela,", "Dinlemişsin,", 2], ["iya.", "belli.", 1]]},
	{"id": "r_cok_tas", "who": "zub", "when": [["stat", "cracked", 220]], "note": "Ubzum yerdeki kırıntıya basmamak için ayaklarını kaldıra kaldıra yürüdü.",
		"say": [["Uru tolu.", "Çok taş.", 1], ["Su una.", "Sen teksin.", 1], ["Vasa ziri.", "Biraz dinlen.", 2]]},
	{"id": "r_siparis", "who": "zib", "when": [["stat", "orders", 12]], "note": "Ziravi eski sipariş kâğıtlarını katlayıp cebine koydu. Atmıyormuş.",
		"say": [["Zab timu,", "Söz verdin,", 1], ["zab vire.", "sözünü tuttun.", 1], ["Uru nema.", "Bunun değeri büyük.", 1]]},
	{"id": "r_anilar", "who": "zab", "when": [["memory_given", "", 4]], "note": "Zaleya defterinden bir sayfa gösterdi. Geri verdiğim her anıya bir çizgi çekmiş.",
		"say": [["Uru lumi", "Çok anı", 3], ["su timu.", "geri verdin.", 1], ["Tavu.", "Sağ ol.", 2]]},
	{"id": "r_eklips", "who": "zab", "level": 2, "when": [["visit", "cocuk", 1]], "stage": "sign", "act": "count", "note": "Zaleya pencerelerin üstündeki adı heceledi. Tutulma demek, dedim. Işığın önünden bir gölge geçer, sonra gider.",
		"say": [["“Eklips.”", "“Eklips.”", 0], ["Uru vasa,", "Epey beklersin", 2], ["luma vela.", "ama ışık geri gelir.", 2]]},
	{"id": "r_yirmi", "who": "zab", "level": 3, "when": [["visit", "sofra", 1]], "note": "Zaleya parmaklarıyla bir şey saydı, başını salladı, baştan saydı.",
		"say": [["On dokuz.", "On dokuz.", 0], ["…Nu.", "…Hayır.", 1], ["Su vela:", "Sen geldin:", 2], ["yirmi.", "yirmi.", 0]]},
]

## What the player notes when somebody drops by, by trust level.
const ARRIVALS := {
	"zib": [["Uzun olan yine eşikte durdu. Bu kez daha kısa.", "Kapıdan önce başı girdi, sonra kendisi.", "Uzun olan geldi, ayak sesini hiç duymadım."],
		["Ziravi geldi. Pelerininin eteği toz içindeydi.", "Ziravi geldi. Raflara göz attı, sonra bana bakıp durdu.", "Ziravi terminaldeki fiyatlara bir göz attı. Beğenmedi."],
		["Ziravi kapıyı çalmadan önce bir şey mırıldanıyordu, içeriden duydum.", "Ziravi bugün acele etmiyor.", "Ziravi pencereden kendi gemisine baktı, sonra bana döndü."],
		["Ziravi içeri girince pelerinini gevşetti.", "Ziravi artık kapıda beklemiyor, doğrudan giriyor.", "Ziravi ilk kez benden önce selam verdi."],
		["Ziravi geldi, kapıyı gülerek açtım.", "Ziravi'yi kapıya vuruşundan tanıyorum artık.", "Ziravi içeri girip hiç sormadan en rahat köşeye geçti."]],
	"zub": [["İri olan geldi, yer hafifçe titredi.", "İri konuk önce kapının eşiğini yokladı.", "İri olan girerken başını eğdi, kapı ona alçak geliyor."],
		["Ubzum eli boş geldi, aletlere bakıyor.", "Ubzum geldi, tavana bakıp başını salladı.", "Ubzum yerde bir vida buldu, avucuma koydu."],
		["Ubzum gelirken menteşeyi elledi. Bir daha gıcırdamadı.", "Ubzum geldi, bugün sakalı tozlu.", "Ubzum tezgâhın bacağını itti, sallanmayınca memnun oldu."],
		["Ubzum yanımda durdu, bir süre hiç konuşmadık.", "Ubzum geldi. Çekiç yerinde mi diye baktı.", "Ubzum'un adımları artık yeri titretmiyor. Ya da ben alıştım."],
		["Ubzum elini omzuma koydu. Ağırdı, iyi geldi.", "Ubzum gevşek vida var mı diye her yere baktı, bulamadı."]],
	"zab": [["Küçük olan kapının kenarından baktı.", "Kapı aralığından kocaman iki göz bakıyor.", "Küçük olan parmak uçlarında içeri girdi."],
		["Zaleya geldi. Dizisinde yeni bir taş vardı.", "Zaleya geldi, duvardaki yazıları okumaya çalışıyor.", "Zaleya tepsideki taşları saydı, sonra bir daha saydı."],
		["Zaleya defterimi istedi. Bir harfimi düzeltti.", "Zaleya yürürken taşları şıkırdıyor.", "Zaleya kendi defterini gösterdi. Her sayfada tek kelime var."],
		["Zaleya bugün iki yeni kelime sordu: ‘raf’ ve ‘niye’.", "Zaleya geldi. Beni görünce taş dizisini çevirdi.", "Zaleya ‘günaydın’ dedi. Burada sabah var mı, ikimiz de bilmiyoruz."],
		["Zaleya adımı ilk seferde doğru söyledi.", "Zaleya bana bir sayfa ayırmış. Üç kelime yazmış, üçüncüsünü söylemedi."]],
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
