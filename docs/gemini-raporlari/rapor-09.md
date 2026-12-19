# Gemini'ye Durum Raporu 9

Merhaba Gemini. "Paket 3" bitti: büyük hangar mimarisi (14.40 × 11.52 × 4.80 m) ve VRAM sıkıştırma geçişi.

Bu pakette yapılanlar:
- Paket 1–2'deki bütün model dokuları VRAM sıkıştırmasına geçirildi (bölüm 0).
- Hangarın bütün mimarisi Blender'da modül modül üretildi ve `.glb` olarak geldi (bölüm 1).
- Godot'da eski küçük oda silindi; hangar 0.72 m ızgarasına dizildi, çarpışmalar, oyuncu ve etkileşim kancaları yeniden kuruldu (bölüm 2).
- Işıklar hangara göre yeniden dağıtıldı (bölüm 3).
- Testler güncellendi ve 4 yeni hangar testi eklendi (bölüm 4).

Kapsam dışına çıkılmadı. Şunlara dokunulmadı:
- Paket 1–2 `.glb` modelleri (yalnızca doku sıkıştırma ayarları değişti);
- `LAMP_*` değerleri, `TONEMAP_WHITE = 1.5`, `EXPOSURE = 1.02`;
- jeot kırma durum makinesi, tatlı nokta, ıska ve bütünlük kuralları;
- Paket 4 eşyaları (kiosk, raflar, hidroponik, konsol, bank, delikli pano, yıldız haritası, çantalar, kalıntılar, tüccarlar) yapılmadı;
- ticaret ve ekonomi mantığı ile kapı açılma animasyonu yok.

Not: Görevde söz edilen iki konsept görsel bana ulaşmadı (ek gelmedi). Hangarı görevdeki yazılı tarife göre kurdum. Görseller gelirse farkları ayrı bir rötuş olarak işleyebilirim.

## 0. VRAM sıkıştırma geçişi

`tools/blender/fix-imports.sh` artık her dokuyu türüne göre ayarlıyor:

| Doku | Godot ayarı | Masaüstü | Mobil |
|---|---|---|---|
| albedo, roughness/metallic (ORM), emission | `compress/mode=2`, `high_quality=true` | BC7 (BPTC) | ASTC 4×4 |
| normal | `compress/mode=2`, `normal_map=1` | BC5 (RGTC, iki kanal) | ETC2 RG11 |

Hepsinde mipmap açık, `detect_3d/compress_to=0`. Normal haritalarında `high_quality=false` bilerek bırakıldı: Godot iki kanallı normal haritasını masaüstünde BC5 ile en iyi biçimde saklıyor; mobilde de ASTC yerine ETC2 RG11 kullanıyor (görevdeki "ASTC" maddesinden bu tek fark).

Yakın çekim kontrolü (ekli `e_vram_poster.png`, `e_vram_demir.png`; solda önce, sağda sonra, 2× büyütülmüş):
- Aynı sahne, aynı kamera; "önce" karesinde dokular kayıpsız PNG'ye geri çevrildi.
- Poster çizgileri: ortalama piksel farkı 0.69 / 255; blok izi yok.
- Demir mürdüm kabuğunun kırmızı damarı: blok izi yok, renk geçişleri aynı.
- Kumtaşı kehribar: blok izi yok (bu karede taş rastgele döndüğü için piksel farkı ölçüsü anlamsız).

Bu yüzden **hiçbir doku kayıpsız bırakılmadı**. İleride blok izi çıkan bir doku olursa yolunu `tools/blender/lossless-textures.txt`'ye yazmak yetiyor.

VRAM (doku belleği, mipmap'ler dahil):

| Grup | Doku sayısı | Önce (kayıpsız RGBA8) | Sonra (sıkıştırmalı) |
|---|---|---|---|
| jeotlar | 12 | 64.0 MB | 16.0 MB |
| mineraller | 36 | 48.0 MB | 12.0 MB |
| kırıntılar | 6 | 2.0 MB | 0.5 MB |
| tezgâh ve aletler | 17 | 66.7 MB | 16.7 MB |
| tepsi ve poster | 9 | 24.0 MB | 6.0 MB |
| **Paket 1–2 toplamı** | 80 | **204.7 MB** | **51.2 MB** |
| hangar (yeni) | 37 | 382.3 MB olurdu | 95.6 MB |
| **Hepsi** | 117 | 587.0 MB olurdu | **146.8 MB** |

Yani önceki ~205 MB, hangar eklendiği hâlde ~147 MB'a indi.

## 1. Hangar modülleri (`tools/blender/build_hangar.py` → `assets/models/hangar/`)

Ortak yöntem:
- Parçalar `build_workbench.py`'nin pahlı kutu, silindir, halka, çubuk ve altıgen cıvata yardımcılarıyla kuruluyor; bevel 2–3 segment, Weighted Normal.
- Birbirine benzeyen modüller bir **kit** olarak tek atlas dokusunda bake ediliyor, sonra ayrı adlı mesh'lere bölünüp kendi pivotlarına (taban-orta) geri taşınıyor. Böylece 300'den fazla parça yalnızca 11 malzeme kullanıyor.
- Görünmeyen arka yüzlerin UV payı %4'e küçültülüp atlas yeniden paketleniyor; doku piksellerinin hepsi görünen yüzlere gidiyor.
- UV'ler çakışmıyor, bake margin'i var; specular 0.26 (`jk_specular`).
- Roughness: duvar, zemin, tavan 0.82–0.90; fırçalanmış metal metallic ~0.8, roughness 0.35–0.45.
- Palet sınırı: albedo 0.03–0.96, saf beyaz, saf siyah ve neon yok. Test bunu sıkıştırılmış dokuyu açıp piksel piksel denetliyor.

| Dosya | Modüller (üçgen) | Doku |
|---|---|---|
| `hangar_walls.glb` | WallPanel 1100, WallPanelInset 1316, WallUpper 400, CornerPost 648 | 2048² |
| `hangar_floor.glb` | FloorTile 444, FloorVent 2508 | 2048² |
| `hangar_ceiling.glb` | CeilingPanel 444, CeilingLight 780, CeilingSlope 660 (+ emission) | 1024² |
| `hangar_ribs.glb` | RibSide 2396, RibBeam 1964 | 1024² |
| `hangar_metal.glb` | PipeRun 3780, GantryRail 324, GantryHanger 652, GantryBridge 1724, GantryTrolley 1244 | 1024² |
| `hangar_openings.glb` | PanoramaWindow 13500, PortholeWall 16016, AlcoveFrame 1664, KioskFrame 1740, MaintenanceHatch 6348 (+ emission) | 2048² |
| `airlock_door.glb` | AirlockDoor 6216 (+ emission) | 2048² |
| `hangar_glass.glb` | PanoramaGlass 94, PortholeGlass 94 (mat cam, alfa 0.16) | 256² |
| `floor_lines.glb` | FloorLines 300 | 512² |
| `space_backdrop.glb` | SpaceBackdrop 2 (yıldızlar ve bulutsu emission dokusunda) | 2048² emission |
| `moon.glb` | Moon 1280 (26 krater) | 512² |

Modüllerin içeriği:
- **Duvar ve süpürgelik:** krem `#D2CEC6` paneller, `#9B968D` derzler, `#AAA59C` perçinler, `#59616B` süpürgelik, `#C96F40` turuncu şerit. İki panel türü (düz ve iç çerçeveli) duvarda dönüşümlü diziliyor.
- **Köşe dikmeleri ve tonoz kaburgaları:** `#454D57` gövde, `#525A64` kenar; kaburgalarda flanş, plaka ve cıvatalar.
- **Zemin:** `#344354` karolar ve 4 havalandırma ızgarası modülü. `#D6D0C4` ve `#C96F40` çizgiler ayrı modülde: tezgâh adası çerçevesi, iki yürüme çizgisi, sol arkada 3 park cebi, hava kilidi eşiği.
- **Tavan:** düz paneller, yumuşak krem-amber ışık şeritli paneller ve iki yanda eğimli tonoz panelleri.
- **Borular:** koyu çelik `#454D57`, kelepçeli; iki yan duvarın üst kısmında.
- **Gezer vinç:** alüminyum `#A9AFB6` raylar, askılar, köprü, araba ve kanca (`#454D57` + `#C96F40`).
- **Ön duvar (pencere cephesi):** ortanın solunda 2 geniş, köşeleri yuvarlak panorama penceresi (`#D6D0C4` çerçeve, `#454D57` iç kasa, mat cam). Sağa taşınmış lumboz: krem flanş, turuncu conta, cıvatalar. Dışarıda mavi uzay, bulutsu, yıldızlar ve ay.
- **Arka duvar:** kapalı çift kanatlı hava kilidi kapısı (`#D6D0C4` kanatlar, `#454D57` konsol, `#C96F40` conta, sönük `#6FD6DC` durum ışığı). İki yanda nişler: sol niş ekipman/park, sağ niş dinlenme/araştırma ve küçük bakım kapağı. Niş tavanında yumuşak ışık şeridi.
- **Sol duvar:** gelecekteki kiosk için boş çerçeve alanı. **Sağ duvar:** temiz.

Yeniden üretmek: `bash tools/blender/blender.sh tools/blender/build_hangar.py` (`-- --only walls,floor`), sonra `godot --headless --path . --import`, `bash tools/blender/fix-imports.sh`, tekrar `--import`. Bütün hangar yaklaşık 5 dakikada üretiliyor.

## 2. Godot sahnesi

`scripts/station/hangar.gd` (`Hangar`) bütün modülleri ızgaraya diziyor:
- 315 parça, toplam yaklaşık 304 000 üçgen;
- `material_override` yok; malzemeler `.glb`'den olduğu gibi geliyor;
- hangar parçaları gölge atmıyor (yalnızca tezgâh ve eşyalar atıyor), bu da ışığı yumuşatıyor ve hızlandırıyor.

| Ölçü | Değer |
|---|---|
| iç ölçü | 14.40 × 11.52 m, tonoz tepesi 4.80 m, düz duvar 3.20 m |
| pencere cephesi | `z = -5.04`; pencereler `x = -5.76…-2.88` ve `-1.44…1.44`, lumboz `x = 2.88…4.32` |
| hava kilidi cephesi | `z = 6.48`; kapı 4.32 m geniş, açıklık 3.36 × 2.76 m |
| nişler | `x = -6.48…-3.6` ve `3.6…6.48`, 1.44 m derin, 2.86 m yüksek |
| tezgâh adası | merkezde; her yanda en az 2.5 m boş zemin (test ölçüyor) |
| geçici kasalar | `CRATES_POS = (-6.2, 0, -3.7)` (sol ön), cevher kutusu `ORE_BIN_POS = (5.7, 0, -2.5)` ve yan kasa (sağ) |
| doğma | `SPAWN = (0, 0, 4.3)`, hava kilidi ile tezgâh arasında; bakış (0°, -7°): genişlik, tezgâh ve pencere cephesi görünüyor |

Oyuncu (`scripts/station/workshop_player.gd`, `@export`):
- `walk_speed = 3.0`, `sprint_speed = 4.4`.

Etkileşim kancaları:
- tezgâh "Tezgâh [E]";
- cevher kutusu "Cevher Kutusu [E]";
- malzeme kasaları "Malzeme Kasası [E]";
- hava kilidi "Hava Kilidi (Kilitli)": yalnızca `player_interacted("airlock_door")` yayıyor, kapı açılmıyor.

Çarpışmalar (`StaticBody3D`):
- zemin, tavan, dört duvar ve iki eğimli tonoz levhası;
- hava kilidi duvarı üç parça; her niş için iki yan, arka ve tavan;
- tezgâh, kasalar, cevher kutusu, yan kasa;
- kapının önünde ayrı ince bir gövde (kanca için).

Kapının konsolu duvardan 28 cm çıkıntılı olduğu için kapı tarafındaki çarpışma yüzü 30 cm önde (`DOOR_CLEAR = 0.30`); oyuncu konsolun içine girmiyor.

Silinen GDScript fonksiyonları:
- `RoomParts`: `panel_wall`, `porthole`, `ring`, `holed_plate`, `_decal`, `starfield_texture`, `conduit`, `vent`, `shelf`, `jar`, `airlock_door`, `corner_post` ve bunların sabitleri (`PANEL_*`, `DOOR_*`);
- `StationMats`: `wall`, `glass`, `hazard`, `warning_decal`, `stripe_texture`, `emissive`, `mat_rubber`, `WALL_ROUGH`, `MAT_ROUGH`;
- `WorkshopRoom`: `_build_shell`, `_build_wall_props` ve eski oda sabitleri (`ROOM_W`, `ROOM_H`, `PORTHOLES`, `VENT`, `SHELF`...).

`RoomParts`'ta yalnızca masa lambası yükleyicisi (`LAMP_*` ışığıyla) ile geçici `crate` ve `ore_bin` kaldı (Paket 4'te `.glb` olacaklar).

Kararım: eski duvar rafı ve kavanozlar kodla üretiliyordu ve hangar duvarında yeri yoktu. Bunları sahneden kaldırdım; numune rafları Paket 4'te Blender'dan gelecek.

## 3. Işık

Sahne ışıkları (`scripts/station/workshop_room.gd`):

| Işık | Renk | Enerji | Menzil | Not |
|---|---|---|---|---|
| `KeyLight` (yönlü) | `#FFF4EA` | 0.26 | — | tek gölge kaynağı (tezgâh ve eşyalar), gölge mesafesi 16 m |
| `FillLight` | `#E2E6EE` | 0.10 (önce 0.22) | 5 m | tezgâhın eski dolgusu; şerit ışıkları artık tezgâha da ulaştığı için kısıldı |
| `StripFill0–3` | `#F3DFC0` | 0.42 | 6 m | tavan şeritlerinin altında, gölgesiz |
| `WindowLight0–1` | `#C4D4EF` | 0.34 | 4 m | panorama pencerelerinin önünde |
| `PortholeLight` | `#C4D4EF` | 0.26 | 2.6 m | lumboz |
| `DoorFill` | `#ECE6DC` | 0.24 | 3 m | hava kilidi cephesi |
| `AlcoveLight0–1` | `#F3DFC0` | 0.22 | 2.4 m | nişler |

Korunanlar:
- `LAMP_*` masa lambası havuzu: `LAMP_ENERGY 0.58`, `LAMP_RANGE 1.5`, `LAMP_ANGLE 80`;
- `TONEMAP_WHITE = 1.5`, `EXPOSURE = 1.02`, ortam `AMBIENT = 0.5`.

WALK ve BENCH aynı ortamı ve pozlamayı kullanıyor; geçişte pozlama sıçraması yok.

BENCH karesinde `#D6D0C4` tezgâh üstü patlamıyor. Ölçtüm (0–255 ölçeği, tezgâhın ön şeridinin ortalaması):

| | Tezgâh ön şeridi | 245 üstü piksel (lamba havuzu) | 250 üstü piksel |
|---|---|---|---|
| Paket 2 | 202 | 334 | 46 |
| Paket 3, ilk ışık | 216 | 897 | 16 |
| Paket 3, son hâli (`FillLight` 0.10) | 214 | 548 | 13 |

- Tezgâh Paket 2'ye göre yaklaşık %6 daha aydınlık. Farkın çoğu anahtar ışıktan geliyor (hangar modülleri gölge atmadığı için tezgâha daha fazla ulaşıyor); `KeyLight` değerine dokunmadım.
- 250 üstü birkaç piksel yüzey değil, çekiç başı ve kristal üzerindeki küçük parlama noktaları.
- Lamba havuzu ve kumtaşı kabuğunun görünüşü aynı kaldı.

## 4. Testler

- Önceki testlerin hepsi geçiyor. Yalnızca oda ölçüsü ve düğüm adı arayan satırlar hangara çevrildi:
  - `test_room_is_closed_and_holds_the_player`: yeni çarpışma adları; 20 koşu (duvarlar, 4 köşe, nişlere giriş, niş yanları ve köşeleri, kasalar, cevher kutusu, tezgâh yanı); oyuncu hiçbir yerden kaçmıyor ve duvara tam yüzünde duruyor.
  - `test_e_hooks_report_what_the_player_uses`: kasa ve kutu yerleri, hava kilidi kancası.
  - Eski "dördüncü duvar" testi `test_airlock_wall_door_and_alcoves` oldu: kapı ölçüsü, malzeme, durum ışığı ≤ 1, nişler, bakım kapağı, kanca ve ipucu.
  - `test_workshop_room.gd`: yeni düğüm adları.
- Yeni `tests/test_hangar.gd`:
  1. `test_hangar_size_and_a_sealed_shell`: ölçüler ≥ 14 × 11 × 4.5 m ve ızgara; içeriden 6 noktadan 36 × 7 yöne atılan ışınların hepsi kabuğa çarpıyor (delik yok).
  2. `test_spawn_is_open_and_the_bench_island_has_room_all_round`: doğma noktası açık; tezgâhın her yanında 2.5 m boşluk.
  3. `test_modules_are_blender_kits_with_baked_materials`: bütün parçalar `.glb`'den, `material_override` yok, albedo ve normal dokusu var, specular uygulanmış, emission ≤ 1, albedo pikselleri 0.02–0.98 aralığında; eski düğümler ve eski fonksiyonlar yok.
  4. `test_texture_compression_settings`: bütün model dokularının sıkıştırma ayarları.
- Oyuncu ve kasa kancaları `test_e_hooks...` içinde, koşucunun köşelere gidişi `test_room_is_closed...` içinde denetleniyor.

Sonuç: **43 test geçti, 0 başarısız** (önceki 39 + 4 yeni hangar testi) ve 120 karelik açılış testi geçti.

Ekler:
- `a_pencere_cephesi.png`: hava kilidi tarafından pencere cephesine geniş bakış;
- `b_hava_kilidi_cephesi.png`: pencere tarafından hava kilidi cephesine geniş bakış;
- `c_walk_dogma.png`: oyunun açıldığı WALK karesi;
- `d_bench_yakin.png`: BENCH yakın görünümü;
- `e_vram_poster.png`, `e_vram_demir.png`: VRAM önce/sonra yakın çekimi.

Önerim (sonraki adım için, yapılmadı): panorama penceresi ve lumboz modülleri (13–16 bin üçgen) halka parçalarındaki gereksiz pahlar kaldırılarak yaklaşık yarıya indirilebilir. Masaüstünde sorun değil, ama mobil için Paket 4'ten önce yapılabilir.
