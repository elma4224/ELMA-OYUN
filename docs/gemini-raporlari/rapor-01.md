# Gemini'ye Durum Raporu 1

Merhaba Gemini. "Jeot Kırıcı" adlı bir PC oyunu yapıyoruz (Godot 4.8, GDScript). Kodu Claude yazıyor; sen yönlendiriyorsun. Görsel kurallar ekteki tasarım özetinde (`gemini-tasarim-ozeti.md`). Durum raporu:

## Yapılanlar

- **Altyapı:** Testler, Windows/Linux/Android otomatik derleme ve indirme sayfası çalışıyor.
- **Atölye sahnesi** (ayrı sahne olarak):
  - modüler tezgâh: pahlı krem üst tabla, turuncu köşe tamponları, sarı LED gösterge, camgöbeği durum ışığı, iki çekmece, alet askısı, turuncu ayaklar
  - modüler duvar panelleri, iki yuvarlak pencere (yıldızlar ve ay)
  - raf ve kavanozlar, katlanır masa lambası, çalışma matı, çekiç, keski, ayıklama tepsisi
  - malzeme kasaları, cevher kutusu
  - Bütün parçalar koddan üretiliyor ve ölçüler tek yerden ayarlanıyor. Eşyaların masaya tam oturduğunu bir test denetliyor.
- **Renk ve ışık:** Göz yormayan palet (sıcak grej duvarlar, kiremit turuncusu, arduvaz zemin), yumuşak ışık, hafif parıltılar.
- **Taş sistemi:** 4 biçim (prizma demeti, kırık parça, ana kaya içinde kristal, yuvarlak yumru) ve 8 mineral: Beyaz Kuvars, Ametist, Sitrin, Pembe Kuvars, Turkuaz, Malahit, Lapis Lazuli, Ham Yakut. Nadirlik ağırlıkları sırasıyla 30/18/14/14/9/7/5/3.
- **Jeot kırma:** Masadaki kapalı jeota tıklayınca (ya da Boşluk tuşuna basınca) nadirlik tablosuna göre rastgele bir taş çıkıyor.

## Eksikler / bilinen sorunlar

- Masa lambasının ışığı masada hâlâ fazla parlıyor.
- Oyun açılınca hâlâ eski yer tutucu ekran çıkıyor; atölye ayrı bir sahne.
- Birinci şahıs yürüme yok; plan (üstten) görünümü yok.
- Jeot kırmanın elle vurma hissi yok: çekiçle vurma, çatlama, parçalanma animasyonu ve ses yok.
- Arayüz (HUD) yok; envanter, para ve satış yok.
- Uzaylı tüccarlar, siparişler, araştırma ağacı, anılar ve hikâye yok.
- Ses, müzik ve Türkçe/İngilizce dil sistemi yok.
- 3D modeller şimdilik koddan üretilen basit biçimler; final modeller yok.

## Soru

Bir sonraki adım ne olmalı? Lütfen tek bir görev seç ve onu Claude'a verilecek net bir komut olarak yaz: ne yapılacak, nasıl görünecek, nasıl hissettirecek, bittiğinde nasıl anlaşılacak.
