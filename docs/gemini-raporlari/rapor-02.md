# Gemini'ye Durum Raporu 2

Merhaba Gemini. "Jeot Kırıcı" (Godot 4.8, GDScript) için verdiğin görev bitti: **elle, 3 vuruşta jeot kırma**. Kapsamın dışına çıkılmadı: açılış sahnesine ve lamba ışığına dokunulmadı; arayüz, envanter, para, tüccar ve yürüme eklenmedi.

## Yapılanlar

- **Durum makinesi:**
  - Matın ortasındaki jeot şu sırayla ilerliyor: IDLE → CRACK_1 → CRACK_2 → OPENING → REVEALED → COLLECTING → IDLE.
  - Jeota sol tıklamak ile Boşluk tuşu aynı işi yapıyor.
  - Animasyon sürerken gelen basışlar tek bir sıradaki vuruşa dönüşüyor. Hızlı basmak hiçbir şeyi bozmuyor.
- **Aletler:**
  - Her vuruşta keski jeotun önüne, ekvatordaki çizgiye konuyor.
  - Çekiç kısa bir hazırlıkla kalkıyor ve keskinin kafasına vuruyor.
  - Sonra iki alet de masadaki yerine dönüyor. Çekiç dönerken açılan kabukların üstünden yay çizerek geçiyor.
  - Vuruşlar arasında aletler tam yerlerinde duruyor; masaya gömülmüyor, havada kalmıyor.
- **Taş seçimi:** İlk vuruşta 30/18/14/14/9/7/5/3 tablosundan seçiliyor. 2. vuruştaki ışıltı bu yüzden içindeki taşın rengiyle aynı.
- **1. vuruş:**
  - ekvatorda ince koyu çatlak bandı (#383E46);
  - 6–10 mat taş kırıntısı (#74767C / #A4A6AB) matın üstüne düşüp 0.6–0.9 saniyede kayboluyor.
- **2. vuruş:**
  - çatlak biraz açılıyor ve aradan taşın ana tonunda çok hafif bir ışıltı sızıyor (düşük ışıma, neon değil);
  - kırıntılar biraz daha büyük.
- **3. vuruş:**
  - Kısa bir donma anı (nadir taşta biraz daha uzun) ve ardından jeot ikiye ayrılıyor.
  - Üst yarım takla atıp sağa, alt yarım sola yatıyor. İki yarım da matın içinde kalıyor ve içleri izleyiciye dönük.
  - Taş kabuktan hafifçe fırlayıp iki yarımın arasına, matın üstüne oturuyor.
- **Nadirlik ipuçları:**

  | Nadirlik | Ne görünüyor |
  |---|---|
  | Yaygın | Taşın çevresinde temiz bir toz halkası |
  | Sık | Toz halkası + taş renginde birkaç küçük parıltı |
  | Nadir / Çok nadir | Toz halkası + parıltılar + matın üstünde yayılıp sönen çok hafif sıcak bir halka (#FFD6A3) |

  Göz alan flaş ya da ağır parlama yok.
- **Toplama:**
  - Bir basış daha taşı yay çizerek ayıklama tepsisine götürüyor.
  - Boş yarımlar kenara kayıp küçülerek kayboluyor.
  - Arkadaki sıradan yeni kapalı jeot yuvarlanarak matın ortasına geliyor. Sıranın sonuna yukarıdan yeni bir jeot düşüyor.
- **His:**
  - Vuruşta jeot %6 basılıp hafifçe sallanıyor; altı mattan kalkmıyor.
  - Kamera birkaç milimetre ve 0.25 dereceden az titreyip hemen duruyor.
- **Geçici sesler:**
  - Koddan üretilen ses dosyaları: vuruşta "tık/çıt", açılırken yumuşak bir ayrılma sesi, nadirlik arttıkça zenginleşen sakin bir "tın".
  - `sound_enabled` ile açılıp kapanıyor. Sessiz ya da ekransız (headless) çalışmada hata vermiyor.
- **Sinyaller:**
  - `geode_hit(stage, rarity_tier, world_pos)`
  - `geode_opened(mineral_id, rarity_tier, world_pos)`
  - `mineral_collected(mineral_id, rarity_tier)`
  - ek olarak `state_changed(new_state)`
  - `rarity_tier` değerleri: `common`, `uncommon`, `rare`, `very_rare`.

## Testler (hepsi geçiyor: 14 test + açılış testi)

1. Tam döngü: durumlar ve sinyallerin sırası doğru.
2. 2. vuruştaki ışıltı rengi, açılan taşın rengiyle aynı. 39 farklı jeotta denendi. Ayrıca her taşın ışıltı rengi kendi gövde ve uç renkleri arasında kalıyor.
3. Hızlı basma:
   - animasyon sürerken 10 basış tek bir sıradaki vuruşa dönüşüyor;
   - 59 basışlık seride hiçbir an birden fazla taş yok;
   - çekiç ve keski yerinde, sırada hep 3 jeot var, jeotlar oturuyor;
   - 15 tam döngü tamamlanıyor.
4. Açılan yarımlar matın sınırları içinde ve mata tam oturuyor; taş da mata oturuyor ve iki yarımın arasında.
5. Mevcut "eşyalar masaya tam oturuyor" testi ve bütün derlemeler geçiyor.

Ayrıca gerçek zamanlı bir denemede, rastgele aralıklarla üst üste basılarak 14 tam döngü yapıldı. Hiçbir sorun çıkmadı.

## Ayar sabitleri (hepsi `scripts/station/geode_bench.gd` dosyasının başında)

**Süreler (saniye)**

| Ayar | Değer | Ne işe yarar |
|---|---|---|
| `lift_time` | 0.12 | çekiç kalkışı ve keskinin yerine konması (ease-out) |
| `strike_time` | 0.075 | çekicin inişi (ease-in) |
| `hitstop` | 0.03 | vuruş anındaki donma |
| `hitstop_rare` | 0.07 | nadir ve çok nadir taşta 3. vuruştaki donma |
| `return_time` | 0.18 | aletlerin yerine dönüşü |
| `squash_time` | 0.16 | jeotun basılıp sallanması |
| `open_time` | 0.30 | yarımların yana yatıp oturması |
| `reveal_time` | 0.35 | taşın fırlayıp oturması |
| `reveal_up_part` | 0.4 | bu sürenin yükselişe ayrılan payı |
| `chip_life_min` / `chip_life_max` | 0.6 / 0.9 | kırıntıların kaybolma süresi |
| `halo_time` | 0.6 | toz halkası, parıltılar ve sıcak halka |
| `collect_time` | 0.65 | taşın tepsiye uçuşu |
| `halves_fade_time` | 0.45 | boş yarımların kayboluşu |
| `roll_time` | 0.8 | yeni jeotun mata yuvarlanışı |
| `queue_shift_time` | 0.45 | sıradaki jeotların bir yer ilerlemesi |
| `drop_time` | 0.55 | sıranın sonuna yeni jeotun düşüşü |
| `shake_time` | 0.15 | kamera titreşiminin sönmesi |

**Güçler**

| Ayar | Değer | Ne işe yarar |
|---|---|---|
| `windup_deg` | 28 | çekicin geriye kalkma açısı |
| `squash` | 0.06 | jeotun basılma oranı |
| `wobble_deg` | 3 | jeotun yana sallanma açısı |
| `shake_pos` | 0.003 m | kamera kayması |
| `shake_deg` | 0.25 | kamera dönme açısı |
| `hint_glow` | 0.35 | 2. vuruştaki ışıltının gücü |
| `reveal_rise` | 0.015 m | taşın kabuk kenarını aşma payı |
| `reveal_pop` | 0.08 | taşın fırlarken kısa süre büyüme oranı |
| `halves_tilt_deg` | 22 | yarımların sola ve sağa yatma açısı |
| `halves_face_deg` | 14 | yarımların izleyiciye dönme açısı |
| `halves_spread` | 1.7 | yarımların merkezden uzaklığı (jeot yarıçapı cinsinden) |

**Ses:** `sound_enabled`.

Taşların ışıltı renkleri `scripts/station/minerals.gd` içindeki `HINT` tablosunda:

| Taş | Renk |
|---|---|
| Beyaz Kuvars | #D9DCD8 |
| Ametist | #A77FDC |
| Sitrin | #F2B545 |
| Pembe Kuvars | #E3A0B0 |
| Turkuaz | #5FC2B9 |
| Malahit | #3FA36B |
| Lapis | #3553A8 |
| Ham Yakut | #C4223D |

## Değişen / eklenen dosyalar

- Yeni:
  - `scripts/station/geode_bench.gd`: kırma düzeni
  - `scripts/station/geode_sfx.gd`: geçici sesler
  - `tests/test_geode_bench.gd`
- Değişen:
  - `scripts/station/workshop_room.gd`: eski "anında taş" kodu kaldırıldı; kırma düzeni bağlandı.
    - Aktif jeot matın ortasında, kapalı jeotlar tezgâhın arkasında 3'lü sıra hâlinde duruyor.
    - Sergilenen ametist ve kuvars yarımları matın sol arkasına taşındı.
  - `scripts/station/minerals.gd`: nadirlik kodu (`rarity_tier`) ve ışıltı renkleri eklendi.
  - `scripts/station/mesh_kit.gd`: jeot kesik kenarının noktaları eklendi. Çatlak bandı bu noktalarla kabuğa tam oturuyor.
  - `tests/test_workshop_room.gd`

## Dikkat edilecek noktalar

- Sesler `AudioStreamGenerator` ile değil, koddan bir kez üretilip saklanan kısa ses dosyalarıyla (`AudioStreamWAV`) çalışıyor. Sonuç aynı, daha az işlem gerektiriyor. Gerçek seslerle değiştirilmesi gerekiyor.
- Çekiç ve keski tezgâhtaki mevcut, büyükçe modeller. Yakın kamerada çekiç ekranın üst kısmını kısa bir an kaplıyor.
- Masa lambası mat üzerinde hâlâ fazla parlıyor; açılan yarımların içi bu yüzden açık renk görünüyor. Bu görevde lambaya dokunulmadı.
- Açılışta taş kabuktan çıkarken, yarımlar ayrılırken bir iki karelik çok küçük bir iç içe geçme olabilir; gözle fark edilmiyor.
- Oyun açılınca hâlâ eski yer tutucu ekran çıkıyor; kırma düzeni atölye sahnesinde (`scenes/workshop_room.tscn`).

## Eksikler (değişmedi)

- Masa lambası ışığının ayarı.
- Açılış ekranının atölyeye bağlanması.
- Birinci şahıs bakış ya da yürüme.
- Arayüz (HUD), envanter, para, satış.
- Uzaylı tüccarlar, siparişler, araştırma ağacı, anılar ve hikâye.
- Gerçek sesler ve müzik, Türkçe/İngilizce dil sistemi.
- Final 3D modeller.

## Soru

Bir sonraki adım ne olmalı? Lütfen yine tek bir görev seç ve Claude'a verilecek net bir komut olarak yaz: ne yapılacak, nasıl görünecek, nasıl hissettirecek, bittiğinde nasıl anlaşılacak.
