---
name: yazi-duzelt
description: Oyundaki ya da belgelerdeki Türkçe yazıları yapay zekâ yazmış gibi durmaktan çıkarır. Yeni bir metin yazılınca (menü, kart, ipucu, defter, konuk cümlesi, rapor), var olan metinler gözden geçirilince ya da sahibi "yazılar yapay duruyor" deyince kullan.
---

# Yazı düzeltme

Liste, Wikipedia'daki "Signs of AI writing" sayfasının işaret ettiği kalıplara dayanır. Sayfa bu ortamdan açılmadığı için kalıplar, o sayfadan yola çıkan açık lisanslı (MIT) `blader/humanizer` becerisinden okundu, Türkçeye ve bu oyuna göre yeniden yazıldı.

Kaynaklar: https://en.wikipedia.org/wiki/Wikipedia:Signs_of_AI_writing · https://github.com/blader/humanizer

## Neye dokunulmaz

- Anlam, sayı, özel ad, kod, tuş adı, `{player_name}`, `%d`, `{e}` gibi yer tutucular aynı kalır.
- Zaten doğal duran cümle olduğu gibi kalır. Tek bir işaret kanıt sayılmaz: üst üste binen kalıplara bak.
- Modellerin üstüne basılı yazı değişirse model de yeniden basılır (`tests/test_prints.gd`). Gerek yoksa değiştirme.
- Kayda giren anahtarlara (`id`, `quality`, `shell`) dokunma.

## Oyunun kendi kuralı (sahibin)

Kısa, sade, günlük Türkçe. Oyuncuya "sen" denir, defterde oyuncu kendi ağzından yazar, konuklar kısa ve gündelik konuşur. Abartılı söz, hazır laf ("Tebrikler!", "Hazır mısın?"), emoji, uzun tire, bol ünlem yok.

## Aranacak kalıplar

Cümlenin kuruluşu:
1. **"X değil, Y."** Olmayan bir iddiaya cevap verir. Doğrudan Y'yi söyle.
2. **Sona yapışan özlü söz.** Son cümle öncekini süslü biçimde yineliyorsa sil.
3. **Üçleme.** "Sessiz, soğuk ve karanlık." Üç şey gerçekten gerekmiyorsa bir ya da iki tane yaz.
4. **Aynı başlangıç.** Arka arkaya gelen satırlar aynı sözle ya da aynı kurulumla başlıyorsa birini boz.
5. **Kesik kesik vurgu.** "Bir taş. Tek bir ses. Sonra hiç." Bağlanabilecek cümleleri bağla.
6. **Sahneleme.** "Asıl mesele şu:", "Şöyle düşün:" gibi girişleri at, söze söyleyeceğinle başla.
7. **Öznesiz edilgen.** "Taşın kırılması gerekmektedir" yerine "Taşı kır".
8. **Yığılmış ihtimal.** "Belki de bir ihtimal olabilir" yerine tek "belki".

Sözcükler:
9. **Büyütme.** Önem taşıyan, dönüm noktası, adeta, eşsiz, zengin, derin, büyüleyen. Ne olduğunu söyle, değerini okuyan bulsun.
10. **Boş bağ.** "ile bağlantılı", "bir parçası olarak", "sayesinde" bir bilgi vermiyorsa çıkar.
11. **Eklenti yorum.** "..., böylece deneyimini zenginleştirir" türü sonları at.
12. **Kaçınılan "var" ve "dır".** "Bünyesinde barındırır" yerine "var".
13. **Dayanaksız kaynak.** "Uzmanlara göre", "bilindiği üzere" yazma.
14. **Çeviri kokusu.** "Bir şeyin tadını çıkar", "kendini ... içinde bul", "zaman ayır" gibi kalıpları Türkçede söylendiği gibi yaz.

Biçim:
15. Uzun tire, kısa çizgiyle ara söz, süs için kalın yazı, her satırı etiketle başlayan liste yok.
16. Başlık ilk cümlede yinelenmez.
17. Sohbet artığı ("Umarım yardımcı olur", "İstersen devam edelim") ve kendini anlatan söz ("bu ekranda ... görebilirsin") yok.
18. Okuyanın az önce gördüğünü yeniden anlatma.

## Nasıl yapılır

1. `python3 tools/yazilar.py` bütün yazıları dosya ve satırıyla döker, `--isaretli` yalnızca kalıba uyanları. İşaret bir ipucudur, hüküm değil.
2. Dosya dosya oku. Yan yana görünen metinleri (bir sayfanın satırları, bir konuğun cümleleri) birlikte oku: tekrar ancak öyle görünür.
3. Şüpheli cümleyi yüksek sesle söyler gibi dene: bir arkadaşına böyle der miydin?
4. Düzelt, sonra değişeni bir daha 1–18 ile karşılaştır. Yeni cümle eskisinden uzunsa durup düşün.
5. Kart ve düğme yazısı uzadıysa sığdığına bak: `tests/test_pages.gd`, `tests/test_tutor.gd`, `tests/test_flight_map.gd`.
6. `tests/test_texts.gd` geçmeli. Makinenin yakalayabileceği yeni bir kalıp bulduysan oraya ekle.

## Örnek

| Eski | Yeni |
|---|---|
| Tebrikler! Eşsiz bir kristal keşfettin! | Nadir bir kristal buldun. |
| Ne yazık ki yeterli kaynağın bulunmamaktadır. | Kaynağın yetmiyor. |
| Bu sadece bir taş değil, bir hatıra. | Bu taşın içinde bir anı var. |
| Harita, taşların konumlarını görüntülemeni sağlar. | Haritada taşların yerini görürsün. |
