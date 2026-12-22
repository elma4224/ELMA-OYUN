class_name MemoryData
extends RefCounted
## The memories kept in the humming stones, in the order they are found. Six of
## the good days, six of the days that ended them. `art` names the picture.

const ORDER := ["su_canlari", "teras", "sari_kapi", "uc_isik", "ekmek_tasi", "okul",
	"tabelalar", "on_dokuz", "susan_canlar", "kagit", "anahtar", "goge"]
const CARDS := {
	"su_canlari": {"title": "Su çanları", "owner": "zab", "dark": false,
		"text": "Kuyunun başında yedi çan vardı, her su için bir tane. Büyükannem çanın sesinden hangi testiyi alacağını anlardı. Ben hep yanlış testiyi götürürdüm."},
	"teras": {"title": "En üst basamak", "owner": "zub", "dark": false,
		"text": "Dağı basamak basamak oyup tarla yapmıştık. En üst basamak bizimdi, dedem manzarası güzel diye orayı istemiş. Az ürün verirdi ama herkes öğle yemeğine bize gelirdi."},
	"sari_kapi": {"title": "Sarı kapı", "owner": "zib", "dark": false,
		"text": "Kapımız sarıydı. Annem her bahar yeniden boyar, eski boyayı kazımazdı. Kapı her yıl biraz kalınlaşırdı."},
	"uc_isik": {"title": "Üç ışık gecesi", "owner": "zib", "dark": false,
		"text": "Yılda bir gece üç ay aynı pencereden görünürdü. O gece kimse uyumaz, herkes komşusundan ödünç aldığını geri verirdi. Borcu olanın aylara bakması ayıptı."},
	"ekmek_tasi": {"title": "Ekmek taşı", "owner": "zub", "dark": false,
		"text": "Ekmeği sıcak taşın üstünde pişirirdik. Taş babama babasından kalmıştı. Üç kuşaktır kullanıldığı için ortası çukurlaşmıştı, ekmek de hep o çukurun şeklini alırdı."},
	"okul": {"title": "Taş alfabe", "owner": "zab", "dark": false,
		"text": "Sınıfta on dokuz kişiydik. Harfleri taşa kazır, taşı eve götürürdük. Öğretmen 'Duvara dizin, alfabeniz olsun' derdi. Bizim evde bir duvar dolmuştu."},
	"tabelalar": {"title": "Yeni tabelalar", "owner": "zib", "dark": true,
		"text": "Bir sabah baktık, sokak tabelaları değişmiş. Yazılar bizim dilimizde değildi. Fırıncı yolu eski adıyla tarif etti diye dükkânını üç gün kapattılar."},
	"on_dokuz": {"title": "On dokuz kişi", "owner": "zab", "dark": true,
		"text": "Okulun kapısına bir kâğıt yapıştırdılar, okul kapandı. Öğretmen o gün dersi bizim evde yaptı. Perdeleri çektik, on dokuz kişi bir masanın etrafına sıkıştık."},
	"susan_canlar": {"title": "Çanlar inerken", "owner": "zab", "dark": true,
		"text": "Önce kuyuyu ölçtüler, sonra çitle çevirdiler. Çanları da 'gürültü yapıyor' diye indirdiler. Büyükannem yine her sabah aynı saatte pencereyi açıp dinledi."},
	"kagit": {"title": "Kâğıt", "owner": "zub", "dark": true,
		"text": "Tarlamıza gitmek için kâğıt istediler. O kâğıdı almak için de tarlanın bizim olduğunu gösteren bir kâğıt lazımdı. Dedem bir avuç toprağı memurun masasına koydu, 'Kâğıdım bu,' dedi."},
	"anahtar": {"title": "Anahtar", "owner": "zib", "dark": true,
		"text": "Evden çıkmamız için bir saat verdiler. Annem kapıyı kilitleyip anahtarı boynuna astı. Dönsek de o kapıyı yerinde bulamayacağımızı ikimiz de biliyorduk."},
	"goge": {"title": "Göğe atılan", "owner": "zab", "dark": true,
		"text": "Unutulmasın diye her şeyi taşlara anlattık. Çanlardan başladık, on dokuz adı tek tek saydık. Sonra taşları göğe attık, toprak gibi bunları da almasınlar diye."},
}


static func info(id: String) -> Dictionary:
	return CARDS[id]
