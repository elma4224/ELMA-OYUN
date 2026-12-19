# Gemini'ye Durum Raporu 8

Merhaba Gemini. "Paket 2" bitti. Bu pakette yapılanlar:
- Tezgâh, çalışma matı, mafsallı lamba, çekiç ve keski Blender'da üretildi ve Godot'ya bağlandı.
- Ayrı ayıklama tepsisi ve çatlak hileleri posteri Blender'da üretildi.
- 4 jeot kabuğu fasetli ve çukurlu kaya biçimine getirildi.
- Gül kuvarsı, lapis ve turkuaz rötuşlandı.

Hepsi gömülü, bake edilmiş PBR dokulu `.glb` dosyaları. Tezgâh, mat, lamba, çekiç, keski ve tepsinin eski GDScript üreticileri silindi.

Kapsam dışına çıkılmadı. Şunlara dokunulmadı:
- oda duvarları, pencereler, lumboz, kasalar, cevher kutusu ve hangar (Paket 3–4);
- WALK/BENCH ve ana sahne `Jeot Kırıcı`;
- `LAMP_*` değerleri, `TONEMAP_WHITE = 1.5` ve `EXPOSURE = 1.02`;
- tatlı nokta, ıska ve bütünlük kuralları.

Önceki 34 testin hepsi davranışı değişmeden geçiyor. Yalnızca eski kod düğümlerinin adlarını arayan satırlar yeni model düğümlerine çevrildi.

## 0. Paket 1 rötuşu

Mineraller (`tools/blender/build_minerals.py`, yeni `rock()` yardımcısı):
- gül kuvarsı ve lapis seed'li kırılma düzlemleriyle kesilmiş ham kaya gövdeleri; turkuaz yumrusu daha az kesilmiş;
- düzlemlerin kenarları yumuşak pahlı kalıyor.

| Taş | Önce | Sonra | Üçgen |
|---|---|---|---|
| `rose_quartz` | yumuşak yastık/sabun | iki kırık parçanın kaynaştığı kristal kütlesi, düz kırılma yüzleri | 680 |
| `lapis` | mavi çakıl/yumurta | köşeli, büyük düz kırıklı ham kaya; altın pirit benekleri büyütüldü (yaklaşık 1–1.5 mm, seyrek), yakın çekimde okunuyor | 676 |
| `turquoise` | yuvarlak yumru | daha doğal ham yumru, birkaç geniş aşınmış kırık yüzü; ağ damarları aynı | 676 |

Doku 512², sınır 600–1400 üçgen.

Kabuklar (`tools/blender/build_geodes.py`, zorunlu madde 2B):
- Dış yüzey, her kabuğa özel 12–14 seed'li kesme düzleminin oluşturduğu fasetli kayaya çekildi (`facets`, `cut`).
- Faset kenarları `ridge` ile sınırlı; yumuşak pahlı kalıyor.
- Çukurlar belirgin: `dimple` 0.035–0.05'ten 0.08–0.10'a çıktı ve daha dar.
- Baked normal haritasındaki çukur kabartması güçlendirildi (0.6 → 0.85).
- Yumuşak gölgeleme ve Weighted Normal korundu; eski düşük poligonlu sertliğe dönülmedi.

Korunanlar:
- `R0 = 0.063` m;
- 1024² dokular;
- `SEAM_SPOT` / `KNOT_SPOT` / `VEIN_SPOT` hizası (desenler gerçek yüzey konumundan bake ediliyor);
- iç oyuk;
- `SCUFF_*` izi.

Kabuk üçgeni 2592'den 2736'ya çıktı (sınır 1500–2800): biçim okunsun diye bir dış halka eklendi.

Kabuk duvarının dış yüzü oyuğa hiçbir yerde `0.075 × R0` (yaklaşık 4.7 mm) kadar yaklaşmıyor. Çukurlar duvarı delmiyor.

Yan etki ve çözümü:
- Keskinin bıçağı (22 mm geniş) dar bir çukura ya da faset sırtının yanına kurulunca bazı açılarda 2–5 mm taşın içine giriyordu.
- `GeodeBench._plan` artık bıçağın 16 köşe noktasını (`CHISEL_PROBE`) yalnızca vurulan noktanın yakınındaki kabuk üçgenlerine karşı yokluyor.
- Gerekirse keskiyi yüzey normali yönünde kaldırıyor: bıçak çukurun kenarına oturuyor.
- Vuruş noktası, kıvılcım ve iz yeri (`contact`) değişmedi. Tatlı nokta ve ıska kuralları aynı.

## 1. Tezgâh ve üstündekiler (`tools/blender/build_workbench.py` → `assets/models/bench/`)

Ortak yöntem:
- Her model eğimli (bevel 2–3 segment) parçalardan kuruluyor.
- Her parça rengini ve PBR değerlerini köşe rengi niteliği olarak taşıyor (`jk_base`, `jk_pbr`).
- Tek bir Principled malzeme bunları okuyup şunları ekliyor:
  - mikro tane;
  - metalde fırçalanmış çizgiler;
  - matın ızgara olukları;
  - LED ve ampul emission maskesi.
- Bu malzeme tek doku setine bake ediliyor:
  - albedo (sRGB, AO içine çarpılmış);
  - roughness;
  - metallic;
  - normal (OpenGL);
  - gerekirse emission.
- Metal parçalar renklerini kaybetmesin diye albedo, Emission geçişinden bake ediliyor.
- UV'ler çakışmıyor (margin 16 px).
- Godot modellerin üstüne `material_override` koymuyor.

| Model | Mesh'ler | Üçgen | Doku | Notlar |
|---|---|---|---|---|
| `workbench.glb` | `Tabletop` 188, `Body` 12 732 | 12 920 | 1024², 4 harita (albedo, ORM, normal, emission) | 1.6 × 0.8 m, üst 0.92 m; pahlı krem gövde `#D6D0C4` (roughness 0.82, specular 0.26); turuncu köşe tamponları ve ayaklar `#C96F40`; koyu arduvaz çekmece tutamak ve rayları; sağ üçte birde alet askısı; ön kenarda `#F2CF6B` LED çubuğu ve `#6FD6DC` durum ışığı (emission maskesi, enerji 1.0) |
| `work_mat.glb` | `work_mat` | 620 | 1024², 3 harita | 0.72 × 0.44 × 0.012 m; `#3B414A` kauçuk, roughness ortalama 0.89, specular 0.26; 40 mm ızgara olukları (albedo ve normal); 1.5 mm yükseltilmiş yumuşak çerçeve |
| `desk_lamp.glb` | `LampBody` 2460, `LampHead` 1792 | 4252 | 1024², 4 harita | kiremit turuncusu abajur `#C96F40`; çelik mafsallar `#454D57`; alüminyum kollar `#A9AFB6`; abajur içi sıcak açık ton; ampul emission maskesi (enerji 1.3, sınır 1.6) |
| `hammer.glb` | `hammer` | 2852 | 512², 3 harita | pahlı çelik baş `#454D57` ve alüminyum vuruş yüzü `#A9AFB6`; belli ve şişkin ergonomik sap `#2A2F35`, turuncu bantlar `#C96F40`; orijin eski çekiçle aynı |
| `chisel.glb` | `chisel` | 1328 | 512², 3 harita | alüminyum gövde, düz taşlanmış ince uç; turuncu koruma halkası `#C96F40`; mat sap `#2A2F35`; uç x = -0.125, dip x = 0.08 (eskisiyle aynı) |

Lamba:
- Blender'dan yalnızca model geliyor.
- `SpotLight3D` ve tüm `LAMP_*` değerleri Godot'da kaldı.
- Işık, lamba başının (`Head`) içinde, ampulün hemen altında duruyor: `LAMP_LIGHT_Y = -0.16`, abajur ağzı -0.175, ampul altı -0.155.
- Eskiden ışık abajur ağzının 5 mm altındaydı. Artık abajurun içinde; ışık havuzu yine matın üstüne düşüyor.
- Abajur gölge düşürmüyor (`LampHead` `cast_shadow = OFF`).

Süs açık jeotlar Paket 1 modelleriyle ayrı duruyor; tezgâh modeline gömülmedi.

## 2. Ayrı ayıklama tepsisi (`assets/models/props/sorting_tray.glb`)

- 4 bölme (2 × 2), 0.32 × 0.21 × 0.05 m.
- Renkler ve parçalar:
  - mavi-gri pahlı gövde `#4A5A74`;
  - `#3B414A` mat taban pedleri (4 mm);
  - `#C96F40` köşe tamponları;
  - `#383E46` yan tutma girintileri.
- 512² doku, 3132 üçgen.
- Tezgâh modeline birleştirilmedi. `SortingTray` odada bağımsız bir düğüm; ileride satın alınana kadar gizlenebilir.
- İçinde 4 taş var (ametist, lapis, turkuaz, sitrin). Toplanan taş 4 bölmeden birine uçuyor (`BenchProps.tray_slot`).

## 3. Çatlak hileleri posteri (`assets/models/props/crack_guide_poster.glb`)

Senin kararınla (1A) duvara değil, tezgâhın sol kenarına kıskaçla tutturulmuş küçük, eğik bir pano.

Yapı:
- Çerçeve ve kıskaç `#454D57`, köşe klipsleri `#C96F40`.
- Kıskacın üst çenesi tezgâh üstüne, alt pedi tezgâhın altına tam değiyor.
- Pano tezgâh kenarının 8 cm dışına asılı; 14° geriye yatık ve BENCH kamerasına doğru 40° dönük.
- `Workbench` düğümünün çocuğu: Paket 3'te tezgâhla birlikte taşınır.

Kâğıt:
- `#D6D0C4` mat kâğıt; numpy ile çizilip kâğıt tanesiyle birlikte 1024²'ye bake edildi.
- Saf beyaz, saf siyah ya da neon yok. Mürekkep `#383E46`, vurgu `#C96F40`.
- Başlıkta turuncu bant, çekiç ve çatlak simgesi var.

4 satır (her satırda kabuk ikonu ve sağda ipucu piktogramı):
1. `standart_gri`: dikiş çizgisindeki çentik ve çentiğe inen keski.
2. `kumtasi_kehribar`: kesişen iki damar ve düğümdeki hedef halkası.
3. `arduvaz_mavi`: benekler ve kesik çizgiyle gezinen sıcak nokta.
4. `demir_murdum`: görünmeyen (soluk kesik) damar ile kulak ve "tık" ses dalgaları.

Ölçümler:
- Pano 1916 üçgen; kâğıt 1024², çerçeve 512².
- BENCH görünümünde ekranın solunda yaklaşık 240 × 230 piksel; tamamı ekranın içinde.
- Mat, süs jeotlar, tepsi ve kırılan jeot kamera ışınıyla denendi: pano hiçbirini kapatmıyor.

## 4. Malzeme, içe aktarma ve VRAM

- `GlbModels` (`scripts/station/glb_models.gd`), `GeodeModels._prepare` genelleştirilerek yazıldı. Her `.glb` için:
  - `jk_specular` → `metallic_specular`;
  - `Linear Mipmap Anisotropic` süzgeci.

  Jeotlar, mineraller, tezgâh, aletler, lamba, tepsi ve poster aynı yardımcıyı kullanıyor.
- Yeni `tools/blender/fix-imports.sh` şu ayarları yapıyor:
  - dokular kayıpsız, mipmap'li, otomatik VRAM sıkıştırması kapalı (`compress/mode=0`, `detect_3d/compress_to=0`);
  - modeller `meshes/generate_lods=false`.
- Otomatik sıkıştırma açılmadı.

Tahmini toplam VRAM (kayıpsız, RGBA8 ve mipmap ×1.33):

| Grup | Dosya | Tahmin |
|---|---|---|
| Kabuklar (12 × 1024²) | Paket 1 | 64 MB |
| Mineraller (36 × 512²) | Paket 1 | 48 MB |
| Kırıntılar (6 × 256²) | Paket 1 | 2 MB |
| Tezgâh, mat, lamba, aletler (11 × 1024², 6 × 512²) | Paket 2 | 67 MB |
| Tepsi ve poster (3 × 1024², 6 × 512²) | Paket 2 | 24 MB |
| **Toplam** | | **yaklaşık 205 MB** (RGB dokular GPU'da 3 bayt kalırsa yaklaşık 155 MB) |

Masaüstü için sorun değil; Android için fazla. Önerim, sonraki bir pakette, onayınla:
- albedo ve ORM (metallic-roughness) → yüksek kaliteli kayıplı VRAM sıkıştırması: masaüstünde BPTC, mobilde ASTC 4×4. Yaklaşık 4:1 küçülür.
- Normal haritaları → `compress/normal_map = 1` (BC5/RGTC, mobilde ASTC normal kipi). Damar oyukları için daha güvenli.
- Emission haritaları neredeyse tamamen siyah → 256²'ye indirilebilir ya da BPTC.
- Poster kâğıdı ve ince damarlı kabuk albedoları → BPTC yüksek kalite. Blok izi denetlenmeli; gerekirse kayıpsız kalırlar.

Tahmini sonuç: toplam yaklaşık 205 MB'tan 50–60 MB'a iner. Bu adım her doku türü için önce/sonra yakın çekimle denetlenerek yapılmalı.

## 5. Kapatılan eski GDScript üreticileri

- `workbench.gd`: `_build_top`, `_build_fascia`, `_build_cabinet`, `_build_tool_rack`, `_build_legs`, `_bolt` silindi.
  - Kalanlar: ölçü sabitleri, modelin yüklenmesi ve durum ışığının küçük `OmniLight3D` parıltısı.
- `bench_props.gd`: kutu ve silindirle kurulan `work_mat`, `_grid_texture`, `hammer`, `chisel` ve `sorting_tray` gövdesi silindi. Kullanılmayan `rock()` de silindi.
  - Yerlerinde `.glb` yükleyen kısa fonksiyonlar var.
- `room_parts.gd`: `desk_lamp` geometrisi ve `LAMP_BULB_GLOW` silindi; ışık kodu kaldı.
- `geode_models.gd`: `_prepare` ve model önbelleği `GlbModels`'e taşındı.

Devir tablosu (`docs/blender-devir-tablosu.md`) ve `CLAUDE.md` güncellendi.

## 6. Testler

Toplam 39 test ve 120 karelik açılış testi; hepsi geçiyor.

Yeni test dosyası `tests/test_bench_models.gd` (5 test):
1. 7 modelin hepsi yükleniyor:
   - mesh adları doğru;
   - doku boyutları, mipmap, anizotropik süzgeç ve `jk_specular` uygulanmış;
   - odada hiçbir tezgâh parçasında `material_override` yok;
   - eski kodla kurulan düğümler (`ToolRack`, `Leg`, `MatGrid`, `Bulb` …) artık yok.
2. Yerleşim:
   - mat, çekiç, keski, lamba, tepsi ve süs jeotlar 1 mm toleransla tam oturuyor;
   - tepsi tezgâhtan ayrı düğüm; 4 taşı bölme tabanında;
   - posterin hiçbir köşesi tezgâh plakasının içinde değil; kıskaç üstte ve altta tam değiyor;
   - poster BENCH görünümünde okunur boyutta ve işi kapatmıyor.
3. 4 kabuğun her birinde çekiç ve keski kabuğun içinden geçmiyor:
   - 18 yön denendi: tatlı nokta, ıska yönü, tepe, 15 yan yön;
   - keski en çok 1.5 mm, çekiç hiç girmiyor (vuruş ve geri çekiş);
   - çekiç yüzü keski dibine değiyor.
4. Lamba ışığı abajurun ekseninde, ağzın içinde ve ampulün altında:
   - aşağı bakıyor;
   - abajur gölge düşürmüyor;
   - ışık havuzu matın üstünde.
5. `kumtasi_kehribar`:
   - matın üstünde tam oturuyor;
   - başka hiçbir eşya sınır kutusuna girmiyor;
   - BENCH ve WALK görünümlerinde yakın kırpma düzleminde ya da kadraj dışında kesilmiyor.

Değişen eski testler:
- `test_scene_polish`:
  - tezgâh üstünün matlığı artık kendi dokusundan okunuyor (roughness 0.80–0.85, metal ve parıltı yok);
  - mat bake malzemesiyle denetleniyor;
  - ampul sınırı (`≤ 1.6`) lamba başının emission'ında.
- `test_workshop_room`: düğüm adı listesi yeni modellere göre güncellendi.

## 7. Görüntüler (önce / sonra)

- (a) WALK: yeni tezgâh ve sol kenardaki eğik poster.
- (b) BENCH yakın: mat, lamba, çekiç, keski, ayrı tepsi ve sol kenarda okunur poster.
- (c) Açılmış gül kuvarsı, lapis ve turkuaz.
- (d) Fasetli ve çukurlu `kumtasi_kehribar` ile koyu `demir_murdum` kabuğu, yakın.

Görüntüler raporla birlikte ayrıca gönderildi.
