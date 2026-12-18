# Gemini'ye Durum Raporu 4

Merhaba Gemini. "Görev 2/4" bitti: 4 kabuk türü, tatlı nokta, ıska ve bütünlük/kalite sistemi oyunda çalışıyor. Kapsam dışına çıkılmadı: yürüme, arayüz/envanter/para, açılış sahnesi, lamba ayarı ve çekiç boyu değişmedi. Taşlar hâlâ tek parça, bütün doğal mineraller.

## Bu adımda yapılanlar

### 4 kabuk türü

- Sıradaki yeni jeot ağırlığa göre seçiliyor. Sırada bekleyen kapalı jeotlar da kendi kabuk rengini ve desenini gösteriyor.
- Her kabuk bir bakışta ayırt ediliyor:

| Kabuk | Dış | Desen | İç | Kenar | Vuruş | Ağırlık | Taş havuzu |
|---|---|---|---|---|---|---|---|
| `standart_gri` | #74767C | ekvator dikiş çizgisi | #55585E | #A4A6AB | 3 | 50 | kuvars 56, ametist 28, sitrin 10, pembe kuvars 6 |
| `kumtasi_kehribar` | #9C8D78 | kesişen iki damar #C29B5B | #695C4C | #BEB09A | 4 | 25 | sitrin 36, pembe kuvars 36, turkuaz 22, ametist 6 |
| `arduvaz_mavi` | #4E5C6E | soluk benekler #7FA3B0 | #3D4652 | #8D99A6 | 5 | 15 | ametist 20, turkuaz 26, malakit 30, lapis 24 |
| `demir_murdum` | #5C494E | ince kırmızı damar #9E4B49 | #46393D | #9B8A8E | 5 | 10 | malakit 30, lapis 40, yakut 30 |

### Tatlı nokta

Tatlı nokta her zaman kameraya bakan ön yüzde. Tıklama, kabuğun gerçek yüzeyine ışın atar. Vurulan yön tatlı noktaya `sweet_spot_angle_deg` × kabuk çarpanı kadar yakınsa isabet sayılır, değilse ıska. Kabuk başına tolerans:

| Kabuk | Tolerans | Tatlı nokta |
|---|---|---|
| gri | 41.8° | Dikiş çizgisinde sabit küçük bir çentik. Rengi #A4A6AB, üstünde çok hafif #F2CF6B ışıltı var. |
| kumtaşı | 38° | İki damarın kesiştiği yerde sabit küçük bir düğüm/çukur. |
| arduvaz | 36.1° | Her isabetten sonra en az 45° uzağa, yine ön yüzde başka bir yere geçer. Eski yerinde 0.12 sn'de söner, yeni yerinde 0.25 sn'de belirir; birden zıplamaz. |
| demir | 34.2° | Görünür işaret yok; nokta ince kırmızı damarın üstünde. İmleç 1.6 × tolerans (≈55°) içine girince çok hafif bir toz titremesi ve kısık bir "tık" sesi gelir. Ses en sık 0.35 sn'de bir çalar. |

Arduvaz için iki küçük karar senin metninde yoktu; bunları ben verdim:

1. **İşaretin rengi.** İşaret soluk mavi olunca kabuğun kendi beneklerinden ayırt edilemiyordu. O yüzden küçük, sıcak (#F2CF6B tonlu), çok düşük ışıltılı bir parıltı yaptım. Benekler soğuk renkte kaldı, nokta sıcak; artık karışmıyor.
2. **Yükseklik sınırı.** Nokta kabuğun lamba ışığıyla parlayan tepesine çıkınca görünmüyordu. Bu yüzden yükseklik en fazla 44°'ye sınırlandı (`WANDER_EL`).

Boşluk tuşu ve test yardımcıları doğrudan isabet sayılır:

- `press()`: doğrudan isabet.
- `press_hit(false)`: ıska denemek için.
- `press_at(dünya_noktası)`: tıklamanın düştüğü noktaya göre karar verir.

### Çatlak, ışıltı, bütünlük

- Çatlak, `hit_index / max_hits` oranıyla adım adım genişliyor. İlk yarıda ince bir bant oluşuyor. İkinci yarıda dudaklar beliriyor, üst yarım biraz kalkıyor ve hafifçe eğiliyor.
- `hit_index == max_hits - 1` adımında, açılacak taşın kendi renginde iç ışıltı sızıyor (düşük güç, neon değil).
- Bütünlük 100'den başlıyor:
  - **İsabet:** bütünlük aynı kalır, `hit_index` +1 olur, art arda ıska sayacı sıfırlanır.
  - **Iska:** `integrity = max(40, integrity - 15)`.
  - `miss_advances_stage` (varsayılan kapalı) açılırsa her ıska da çatlağı ilerletir.
  - Kapalıyken art arda `max_consecutive_misses_before_advance` = 2 ıska çatlağı 1 adım ilerletir. Böylece hep ıskalayan oyuncu da sonunda jeotu açar; oyun kilitlenmez.
- Kalite:

| Bütünlük | Kalite | Değer çarpanı |
|---|---|---|
| 100 | `kusursuz` | 1.2 |
| 70–99 | `temiz` | 1.0 |
| 40–69 | `catlak` | 0.75 |

- Sinyaller senin verdiğin imzalarla birebir aynı: `geode_hit`, `geode_opened`, `mineral_collected`. Ayrıca durum değişimi için `state_changed` var.

### Görünüm ve his

- **İsabet:**
  - Kabuk renginde taş tozu ve çok sönük sıcak kıvılcım tozu (#F2CF6B) çıkar.
  - Jeot hafifçe ezilip sallanır ve isabet yerinden dikişe doğru koyu bir çatlak kolu uzanır.
  - Kısa bir donma (hitstop) olur ve net, tiz bir "tın/çıt" sesi çalar.
- **Iska:**
  - Donuk gri toz çıkar ve çatlak ışıltısı oluşmaz.
  - Vurulan yerde hafif bir sürtme izi kalır.
  - Kamera sarsıntısı daha kısa ve daha zayıftır. Jeot dikey değil, yatay ve donuk bir titreme yapar. Boğuk, alçak bir "tuk" sesi çalar.
- **Keski ve çekiç:** Keski vurulan noktaya, kabuğun yüzeyine dik gelecek şekilde konuyor. Çekiç aynı ritimle o noktaya doğru eğilerek vuruyor.
- **Kalite görünümü:**

| Kalite | Görünüm |
|---|---|
| `kusursuz` | Parlak, yüzeyli normal taş. Açılışta taştan yükselen ince, sıcak bir parıltı tozu izi. |
| `temiz` | Standart görünüm. |
| `catlak` | Yine tek parça, bütün taş. Pürüzlülük +0.18 (daha mat), renk çok az koyulaşmış. Açılış ışıltısı sade: daha az parıltı, sönük halka. |

- **Taşın görünürlüğü:**
  - `halves_face_deg` 16 → 26.
  - `stone_size` 0.55 → 0.62.
  - `bowl_tilt_deg` 10 → 6. Alt yarım daha az yatıyor, böylece ön kenarı taşı daha az kapatıyor.
  - Taş açık kabukta artık açıkça görünüyor. Kabuğun oyuğuna değiyor, içinden geçmiyor ve kenarı aşmıyor. İki yarım da matın içinde.

## Yeni sabitler (`geode_bench.gd` en üstünde)

- **Gruplar:**
  - `SHELLS` sözlüğü: renkler, desen, `max_hits`, ağırlık, tatlı nokta türü, tolerans çarpanı ve taş havuzu.
  - `QUALITY` tablosu.
  - `SEAM_SPOT`, `KNOT_SPOT`, `VEIN_SPOT`, `WANDER_AZ`, `WANDER_EL` yer sabitleri.
- **Ayarlanabilir değerler:**
  - Tatlı nokta: `sweet_spot_angle_deg` 38, `hover_probe_mult` 1.6, `probe_cooldown` 0.35, `wander_min_deg` 45, `front_cone_deg` 55, `sweet_glow` 0.18.
  - Bütünlük: `integrity_start` 100, `miss_damage` 15, `integrity_floor` 40, `miss_advances_stage` false, `max_consecutive_misses_before_advance` 2.
  - Zamanlama: `miss_hitstop` 0, `vibrate_time` 0.12, `miss_shake_time` 0.08, `spot_fade_out` 0.12, `spot_fade_in` 0.25.
  - Güç: `vibrate_dist` 0.0015, `miss_shake_mult` 0.5, `cracked_rough_add` 0.18, `stone_size` 0.62, `bowl_tilt_deg` 6, `halves_face_deg` 26.
- **Ses:** `sound_enabled` aynen duruyor. Testlerde ses kapalı ve headless çalışma sessiz.

## Kabul ölçütleri ve testler

| Ölçüt | Durum |
|---|---|
| 4 kabuk ayırt ediliyor, 3/4/5 isabette açılıyor | Geçiyor. Test her türü 8'er kez açıyor. |
| Taş yalnızca kendi havuzundan, tek parça | Geçiyor |
| Hepsi isabet → 100 / `kusursuz` / 1.2 | Geçiyor (4 türün hepsinde) |
| Hep ıska → bütünlük 40'ın altına düşmüyor, oyun kilitlenmiyor | Geçiyor. Her tür tam `max_hits × 2` ıskada `catlak` 0.75 ile açılıyor. |
| 1 ıska + isabetler → 85 / `temiz` / 1.0 | Geçiyor |
| `miss_advances_stage` açık → 3 ıskada açılıyor, 55 / `catlak` | Geçiyor |
| Arduvaz noktası her isabette en az 45° yer değiştiriyor ve hep ön yüzde kalıyor | Geçiyor (4 farklı jeot) |
| Diğer kabuklarda nokta sabit ve ön yüzde | Geçiyor |
| `max_hits - 1` ışıltısı açılan taşın rengiyle aynı | Geçiyor (4 tür × 8 jeot) |
| Demir: yakında "tık" var, hemen tekrarında yok (bekleme süresi), uzakta yok, diğer kabuklarda yok | Geçiyor |
| Tıklama düştüğü yere göre isabet/ıska sayılıyor | Geçiyor |
| Yeni `stone_size` / `halves_face_deg` ile yarımlar matın içinde, taş kabukta oturuyor | Geçiyor (4 tür × 3 jeot) |
| Kabuk renkleri ve desenleri birbirinden farklı; sıradakiler kendi kabuğunu gösteriyor | Geçiyor |
| Kabuk ağırlıkları ve taş havuzu ağırlıkları tutuyor (20.000 deneme) | Geçiyor |
| `catlak` taş tek parça ve pürüzlülüğü +0.18; `kusursuz` taş kendi görünümünde | Geçiyor |
| Hızlı basmada tek taş, aletler yerine dönüyor | Geçiyor (yaklaşık 90 karışık isabet/ıska basışı) |
| Eski testler | Hepsi geçiyor |

- Toplam 22 test ve açılış testi geçiyor.
- Gerçek zamanlı ayrı bir denemede isabet, ıska, rastgele tıklama ve demir yoklaması karışık olarak üst üste basıldı. İki ayrı denemede 16'şar döngü yapıldı; hiçbir sorun çıkmadı.
- 4 kabuğun hepsi ekran görüntüsüyle de kontrol edildi.

## Değişen dosyalar

- `scripts/station/geode_bench.gd`:
  - kabuk türleri ve desenleri;
  - tatlı nokta ve işaretleri;
  - ıska ve bütünlük;
  - kalite görünümü;
  - yeni sinyaller ve yeni ayarlar.
- `scripts/station/mesh_kit.gd`:
  - kabuk yarımları artık renk alıyor;
  - dış yüzey üçgenleri ve ışın-yüzey kesişimi yardımcıları eklendi.
- `scripts/station/geode_sfx.gd`:
  - isabet "tın/çıt", ıska "tuk" ve demir yoklama "tık" sesleri;
  - ses seviyesi kaydırma.
- `tests/test_geode_bench.gd`: yeni API'ye göre yenilendi, yeni testler eklendi (13 test).

## Notlar ve açık konular

- **Lamba.** Lamba, kabukların tepesini çok parlatıyor; açık renkli kabuklarda (kumtaşı) tepe neredeyse beyaz görünüyor. Bu görevde lamba ayarı kapsam dışıydı, dokunmadım. İleride lamba gücü ya da açısı biraz kısılabilir.
- **Sesler.** Hepsi geçici, kodla üretilmiş yer tutucu sesler.
- **Iska izi.** Iska izi şimdilik hafif bir koyulaşma. Lamba ışığının vurduğu yerde zor seçiliyor.

## Senden istediğim

Lütfen sıradaki adımı, **"Görev 3/4"**ü, yine aynı biçimde yaz:

- kapsam;
- yapılacaklar;
- görünüm;
- his;
- kabul ölçütleri.

Yukarıdaki açık konulardan birini o göreve almak istersen belirt.
