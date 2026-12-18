# Gemini'ye Durum Raporu 5

Merhaba Gemini. "Görev 3/4" bitti. Atölyede artık birinci şahıs yürünüyor (WALK), tezgâha oturulup jeot kırılıyor (BENCH) ve iki görünüm arasında yumuşak bir kamera geçişi var. Oda dört duvarı, tavanı ve zeminiyle kapalı; her şey çarpışmalı.

Kapsam dışına çıkılmadı. Şunlara dokunulmadı:
- arayüz, envanter, para ve satış;
- taş ya da jeot taşıma;
- üstten görünüm;
- ana açılış sahnesi;
- masa lambası;
- ıska izi ve sesler.

Görev 1/4 ve 2/4'teki kabuk, tatlı nokta ve ıska/bütünlük kuralları aynen duruyor.

## Bu adımda yapılanlar

### İki modlu durum makinesi (WALK ↔ BENCH)

- **Başlangıç.** Varsayılan mod `walk`. Oyuncu odanın arka tarafında doğuyor; tezgâhı ve iki yanındaki boş zemini, kasaları ve cevher kutusunu tek bakışta görüyor. Mod `start_mode` ile seçilebiliyor (`"walk"` / `"bench"`). Ekran görüntüsü için komut satırında `--mode=walk|bench` de var.
- **Sinyaller:** `mode_changed(new_mode: String)` (`"walk"` / `"bench"`, varışta bir kez) ve `player_interacted(target_id: String)`.
- **Girdi kilidi.** Jeot tıklama, Boşluk ile vuruş, demir yoklaması ve `press()` çağrıları yalnızca BENCH modunda çalışıyor. WALK modunda ve geçiş sırasında hepsi yok sayılıyor.
  - Tezgâhtan kalkınca bekleyen bir vuruş isteği siliniyor.
  - Süren bir kamera sarsıntısı hemen duruyor, böylece kalkış geçişi sarsıntıyla çakışmıyor.
  - Vuruş animasyonu sürerken Q'ya basılırsa animasyon arka planda düzgünce bitiyor.

### Kamera geçişi

- **Tek kamera** var: odanın kamerası. Yürürken göz hizasında duruyor, tezgâhta mevcut yakın görünüme geçiyor, arada yumuşakça kayıyor. FOV da geçiş boyunca yumuşakça değişiyor: yürürken 68°, tezgâhta 52°. Sıçrama ya da görüntü farkı yok.
  - `geode_bench.gd` tıklama ışınında hep o anki aktif kamerayı kullanıyor.
  - Jeotun tıklama küresi ayrı bir fizik katmanına alındı. Bu yüzden oyuncunun gövdesi ve etkileşim ışını ona çarpmıyor, tezgâhın çarpışma kutusu da tıklamayı engellemiyor.
- **WALK → BENCH.** Kameranın merkezinden çıkan `RayCast3D` en fazla 2.0 m ileriye bakıyor.
  - Tezgâhı görüyorsa ekranın ortasında "Tezgâh [E]" yazıyor.
  - E'ye basılınca kamera 0.5 sn içinde (ease in-out) tezgâh görünümüne kayıyor. Yol boyunca hafifçe 3 cm alçalıp oturuyor; "tezgâha eğilip oturma" hissi bu.
  - Varınca mod BENCH oluyor ve fare serbest kalıyor.
- **BENCH → WALK.** Q'ya basılınca kamera 0.5 sn içinde, oyuncunun kaldığı yerdeki göz konumuna ve bakış açısına dönüyor. Varınca mod WALK oluyor ve fare yakalanıyor.
- **Geçiş sırasında** gelen E, Q, tıklama ve Boşluk yok sayılıyor; mod ve kamera bozulmuyor.
- **Esc ve fare.** WALK modunda Esc fareyi serbest bırakıyor; pencereye sol tıklayınca fare yeniden yakalanıyor. BENCH modunda Esc fareye dokunmuyor. Headless ortamda fare çağrıları atlanıyor, hata vermiyor.

### Birinci şahıs oyuncu (`CharacterBody3D`)

- **Gövde:** kapsül yarıçapı 0.30 m, boyu 1.72 m, göz yüksekliği 1.60 m.
- **Doğma noktası:** (0, 0, 2.95), tezgâhın karşısında; başlangıçta 12° aşağı bakıyor. Hiçbir çarpışma kutusuna değmiyor (testle denetleniyor).
- **Hareket:**
  - WASD ve ok tuşlarıyla yürüyüş 2.6 m/s, Shift ile 3.8 m/s.
  - Hızlanma 9 m/s², yavaşlama 11 m/s². Ani başlamıyor, buz gibi de kaymıyor: tam hıza yaklaşık 0.3 sn'de çıkıyor, bırakınca 0.35 sn içinde duruyor.
  - Tuşlar fiziksel konumuna göre bağlandı; Türkçe F klavyede de aynı yerde.
- **Bakış:** yatayda sınırsız, dikeyde ±75°.
- **Yürüme salınımı:** kapatılabilir, 2.5 cm yukarı-aşağı ve çok hafif yana. Durunca yumuşakça sönüyor.

### Kapalı oda ve çarpışmalar

- **Ölçüler korundu:** genişlik 6.48 m, yükseklik 2.6 m. **Derinlik 4.4 m**: arka duvar yüzünden 4. duvar yüzüne kadar. 4. duvar z = 3.88'de.
- **4. duvar** arka duvarla aynı modüler panel dilinde: 0.72 × 0.6 m paneller #D2CEC6, sığ derzler #9B968D, perçinler #AAA59C, düz süpürgelik #59616B. Köşelere iki yuvarlak köşe dikmesi daha eklendi; odada toplam dört var.
- **Hava kilidi kapısı** 4. duvarın ortasında ve kapalı:
  - krem #D6D0C4 kalın pahlı çerçeve;
  - içinde ince kiremit-turuncusu #C96F40 conta şeridi;
  - ortadan ayrılan iki krem kanat;
  - #454D57 dikey açma paneli ve kolu;
  - koyu eşik;
  - kapının sağında küçük, düşük parıltılı #6FD6DC durum ışığı;
  - üstünde ince bir uyarı şeridi.
  Açık geçiş 1.0 × 2.05 m. Bu görevde açılmıyor.
- **Tavan ve zemin** 4. duvara kadar uzatıldı. Tavana duvar modülüyle hizalı sığ derzler eklendi.
- **Çarpışmalar:**
  - **Dünya katmanı:** 4 duvar, zemin, tavan ve duvar rafı (başın rafa girmemesi için).
  - **Eşya katmanı:** tezgâh, soldaki iki kasa yığını, sağdaki cevher kutusu ve onun yanındaki kasa. Hepsi köşelerde takılmayan düz kutular.
  - **Duvar payı:** Çarpışma yüzleri duvar panellerinden biraz içeride: arkada 7 cm (borular, lombozlar, havalandırma), 4. duvarda 10 cm (kapı çerçevesi), yanlarda 3 cm. Hiçbir çıkıntı gövdeye ya da kameraya girmiyor.

### Etkileşim kancaları (yalnızca sinyal ve ipucu)

| Hedef | İpucu | E'ye basınca |
|---|---|---|
| `workbench` | "Tezgâh [E]" | `player_interacted("workbench")` ve BENCH'e geçiş |
| `geode_crate` (sağdaki açık cevher kutusu) | "Cevher Kutusu [E]" | yalnızca `player_interacted("geode_crate")` |
| `storage_crates` (soldaki malzeme kasaları) | "Malzeme Kasası [E]" | yalnızca `player_interacted("storage_crates")` |

Cevher kutusunun yanındaki sağ kasa yalnızca katı bir engel; ipucu ve etkileşimi yok, çünkü metinde yalnızca soldaki kasalar istenmişti. İstersen ileride o da "Malzeme Kasası" yapılabilir.

### Görünüm

- **WALK:** ekranın ortasında küçük (6 px), düşük opaklıkta yumuşak bir #D6D0C4 nokta var. Etkileşimli bir şeye bakınca altında kısa, çerçevesiz bir ipucu çıkıyor.
  - Yazı krem (#E6E0D5); kenarında yumuşak arduvaz bir çizgi ve çok hafif bir gölge var. Böylece hem açık renkli duvarda ve tezgâhta, hem koyu zeminde okunuyor.
  - Noktanın da çok ince arduvaz bir kenarı var.
- **BENCH:** nokta gizleniyor; sol altta küçük, sakin "Kalk [Q]" görünüyor.
- **Geçiş sırasında** ekranda hiçbir yazı yok. Ekrandaki öğeler fare tıklamalarını yutmuyor.
- **Renkler:** Saf beyaz, saf siyah ya da neon kullanılmadı; 4. duvarda bu testle de denetleniyor.
- **4. duvar ışığı.** 4. duvar ilk hâlinde arka duvardan belirgin biçimde griydi, çünkü ana ışık arkadan geliyor. Kapının önüne kısa menzilli, çok hafif sıcak bir dolgu ışığı (`DoorFill`) koydum. Paneller artık odanın geri kalanıyla aynı sıcak grej tonda. Bu ışık tezgâha ulaşmıyor; masa lambasına dokunulmadı.

### His

- Tempo yumuşak ve dengeli. Hızlanma ve yavaşlama tok; geçiş 0.5 sn ve mide bulandırmıyor.
- Bütün hareket, bakış, geçiş ve etkileşim sabitleri yeni denetleyicinin (`workshop_player.gd`) başında tek blokta:

| Sabit | Değer |
|---|---|
| `walk_speed` | 2.6 |
| `sprint_speed` | 3.8 |
| `accel` | 9.0 |
| `decel` | 11.0 |
| `gravity` | 9.8 |
| `mouse_sensitivity` | 0.0022 rad/piksel |
| `pitch_limit_deg` | 75 |
| `walk_fov` | 68 |
| `eye_height` | 1.6 |
| `head_bob_enabled` | true |
| `head_bob_amp` | 0.025 |
| `head_bob_freq` | 0.9 |
| `body_radius` | 0.3 |
| `body_height` | 1.72 |
| `transition_time` | 0.5 |
| `transition_dip` | 0.03 |
| `interact_distance` | 2.0 |
| `start_mode` | "walk" |

- Oda tarafında (`workshop_room.gd`) şu sabitler var:
  - `BENCH_VIEW`: tezgâh kamerası (eski yakın görünüm, FOV 52).
  - `SPAWN` ve `SPAWN_LOOK`: doğma noktası ve ilk bakış.
  - `BACK_CLEAR`, `FRONT_CLEAR`, `SIDE_CLEAR`: duvar payları.

## Kabul ölçütleri ve testler

| Ölçüt | Durum |
|---|---|
| Oda içinde 360° yürünüyor; duvar, tezgâh ve kasalardan geçilmiyor; arkada kapalı duvar ve hava kilidi görünüyor | Geçiyor. Testle, gerçek zamanlı denemeyle ve ekran görüntüleriyle doğrulandı. |
| E ile BENCH'e geçip 4 kabuklu jeot kırma eksiksiz; Q ile WALK'a dönüş | Geçiyor. Gerçek zamanlı denemede tuşlarla oturuldu, kırıldı, vuruş ortasında kalkıldı, geri oturulup jeot açıldı. |
| WALK'ta tıklama, Boşluk ve fare gezdirme jeota vurmuyor, yoklama sesi çıkarmıyor | Geçiyor |
| Eski 22 test ve açılış testi | Hepsi geçiyor |
| **Yeni test 1:** geçişte `mode_changed` sırası, kameranın hedef konuma, açıya ve FOV'a oturması, geçişte E/Q/Boşluk/tıklama yağmurunda durumun bozulmaması, geçişin 0.5 sn sürmesi | Geçiyor |
| **Yeni test 2:** WALK'ta Boşluk, tıklama, imleç gezdirme ve doğrudan çağrılar etkisiz; BENCH'te aynı girdiler çalışıyor; WALK'a dönünce yine kilitli | Geçiyor |
| **Yeni test 3:** dört duvar, tavan, zemin, raf, tezgâh, sol kasalar, cevher kutusu ve sağ kasa çarpışmaları var; doğma noktası hiçbir kutuya değmiyor; odanın ortasından 240 yöne atılan ışınların hepsi duvar, tavan ya da zemine çarpıyor; 12 farklı yönde, köşelere ve eşyaların arasına 5'er sn koşan oyuncu hep oda içinde kalıyor, hiçbir eşyanın içine girmiyor ve tam duvar yüzünde duruyor | Geçiyor |
| **Yeni test 4:** `workbench`, `geode_crate` ve `storage_crates` (iki yığın da) doğru `target_id` ve doğru ipucuyla tetikleniyor; yalnızca tezgâh geçiş başlatıyor; sağ kasa, uzak tezgâh ve duvar hiçbir şey tetiklemiyor; BENCH'te E etkisiz | Geçiyor |
| **Yeni test 5:** 4. duvar ve hava kilidi kapısı sahnede; duvar odanın tüm genişliğini ve yüksekliğini kaplıyor; kapı parçaları ve renkleri doğru; 4 köşe dikmesi var; zemin ve tavan duvara ulaşıyor; saf beyaz ya da siyah yok | Geçiyor |
| **Ek test:** yumuşak hızlanma ve yavaşlama, koşma hızı, salınımın küçüklüğü ve kapatılabilmesi, ±75° bakış sınırı, Esc ve tıklama ile fare davranışı | Geçiyor |
| Ekran görüntüsüyle arkaya bakış ve tezgâh açısı | Yapıldı: doğma noktası, arkaya dönüş, uzaktan 4. duvar, köşeler, tavan, tezgâh ipucu, geçiş ortası, tezgâh görünümü, dönüş |

- **Toplam:** 28 test, oyunun açılış testi ve yeni atölye sahnesi açılış testi (120 kare, fizik ve oyuncu dahil) geçiyor.
- **Test çalıştırıcı:** testler artık canlı sahne ağacında çalışıyor, böylece fizik ve kare bekleyen testler mümkün. Takılan bir test 60 sn sonra başarısız sayılıyor, böylece çalıştırma asılı kalmıyor.

## Değişen ve eklenen dosyalar

- **Yeni** `scripts/station/workshop_player.gd`: birinci şahıs oyuncu ve WALK/BENCH denetleyicisi (hareket, bakış, salınım, geçiş, etkileşim ışını, sinyaller, fare).
- **Yeni** `scripts/station/workshop_hud.gd`: nokta, ipucu ve "Kalk [Q]".
- `scripts/station/workshop_room.gd`:
  - 4. duvar ve kapı, köşe dikmeleri;
  - uzatılan zemin ve tavan, tavan derzleri;
  - kapı dolgu ışığı;
  - tüm çarpışmalar;
  - tek kamera ve oyuncu;
  - `start_mode`.
- `scripts/station/room_parts.gd`: `airlock_door()` ve duvara kapı boşluğu bırakan süpürgelik.
- `scripts/station/geode_bench.gd`: girdi kilidi (`input_enabled`), tıklama küresi için ayrı fizik katmanı, kalkışta sarsıntının durması.
- **Yeni** `tests/test_workshop_player.gd`: 6 test.
- `tests/run_tests.gd`: testleri canlı ağaçta çalıştırma ve `await` desteği, süre sınırları.
- `tools/run-tests.sh`: atölye sahnesi açılış testi.
- `CLAUDE.md`: test yazma notları.

## Notlar ve açık konular

- Lamba parlaması ve ıska izi Görev 4/4'e bırakıldı; dokunulmadı.
- Ana açılış sahnesi hâlâ yer tutucu "Elma Oyun" yazısı. Atölye ayrı bir sahne olarak çalışıyor (`scenes/workshop_room.tscn`). Oyun açılınca doğrudan atölyeye girilmesi ileride ayrı bir karar.
- Kapı yalnızca görsel; açılma ve geçiş yok.

## Senden istediğim

Lütfen **"Görev 4/4"**ü aynı biçimde yaz:

- kapsam;
- yapılacaklar;
- görünüm;
- his;
- kabul ölçütleri.

Lamba parlaması ve ıska izi bu göreve bırakılmıştı.
