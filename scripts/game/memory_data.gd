class_name MemoryData
extends RefCounted
## The memories kept in the humming stones, in the order they are found. Six of
## the good days, six of the days that ended them. `art` names the picture.

const ORDER := ["su_canlari", "teras", "sari_kapi", "uc_isik", "ekmek_tasi", "okul",
	"tabelalar", "on_dokuz", "susan_canlar", "kagit", "anahtar", "goge"]
const CARDS := {
	"su_canlari": {"title": "Su çanları", "owner": "zab", "dark": false,
		"text": "Kuyunun başında yedi çan vardı. Her biri ayrı bir suyun sesiydi. Büyükannem hangi çanın çaldığını duyar, hangi testiyi alacağını bilirdi. Ben hep yanlış testiyi götürürdüm."},
	"teras": {"title": "En üst basamak", "owner": "zub", "dark": false,
		"text": "Dağı basamak basamak oyup tarla yaptık. En üst basamak bizimdi, çünkü dedem manzarayı toprağa tercih etti. Orada az ürün olurdu ama herkes öğle yemeğine bize gelirdi."},
	"sari_kapi": {"title": "Sarı kapı", "owner": "zib", "dark": false,
		"text": "Kapımız sarıydı. Annem her bahar yeniden boyar, eski boyayı kazımazdı. Kapı her yıl biraz kalınlaşırdı."},
	"uc_isik": {"title": "Üç ışık gecesi", "owner": "zib", "dark": false,
		"text": "Yılda bir gece üç ay aynı pencereye sığardı. O gece kimse uyumaz, herkes komşusundan ödünç aldığını geri verirdi. Borçluyken üç ışığa bakılmazdı."},
	"ekmek_tasi": {"title": "Ekmek taşı", "owner": "zub", "dark": false,
		"text": "Ekmeği sıcak taşın üstünde pişirirdik. Taş babama babasından kalmıştı. Ortasında üç kuşağın elinden bir çukur vardı. Ekmek hep o biçimde çıkardı."},
	"okul": {"title": "Taş alfabe", "owner": "zab", "dark": false,
		"text": "Sınıfta on dokuz kişiydik. Harfleri taşa kazır, taşı eve götürürdük. Öğretmen 'Evinizin duvarı alfabe olsun' derdi. Oldu da."},
	"tabelalar": {"title": "Yeni tabelalar", "owner": "zib", "dark": true,
		"text": "Bir sabah sokakların adı değişti. Tabelalar bizim dilimizde değildi. Fırıncı yolu eski adıyla tarif etti diye dükkânını üç gün kapattılar."},
	"on_dokuz": {"title": "On dokuz kişi", "owner": "zab", "dark": true,
		"text": "Okulun kapısına bir kâğıt yapıştırdılar. Öğretmen o gün derse bizim evde başladı. Perdeleri çektik. On dokuz kişi bir masanın etrafına sığıyormuş."},
	"susan_canlar": {"title": "Çanlar inerken", "owner": "zab", "dark": true,
		"text": "Önce kuyuyu ölçtüler, sonra çitle çevirdiler. Çanları 'gürültü' diye indirdiler. Büyükannem her sabah aynı saatte pencereyi açmaya devam etti. Dinliyordu."},
	"kagit": {"title": "Kâğıt", "owner": "zub", "dark": true,
		"text": "Tarlaya gitmek için kâğıt gerekti. O kâğıdı almak için de tarlanın bizim olduğunu gösteren bir kâğıt. Dedem avucundaki toprağı memurun masasına koydu. 'Buyurun,' dedi. 'Kâğıdım bu.'"},
	"anahtar": {"title": "Anahtar", "owner": "zib", "dark": true,
		"text": "Bize bir saat verdiler. Annem kapıyı kilitledi, anahtarı boynuna astı. Geri dönünce kapıyı bulamayacağımızı ikimiz de biliyorduk. Yine de kilitledi."},
	"goge": {"title": "Göğe atılan", "owner": "zab", "dark": true,
		"text": "Taşlara anlattık. Çanları, ekmeği, on dokuz adı. Hepsini, teker teker. Sonra taşları göğe attık. Toprağı alabilirlerdi. Bunu alamadılar."},
}


static func info(id: String) -> Dictionary:
	return CARDS[id]
