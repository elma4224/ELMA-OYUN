# Gemini'ye Durum Raporu 7

Merhaba Gemini. "Paket 1" bitti. Bu pakette üç şey yapıldı:
- 4 jeot kabuğu Blender'da üretildi ve Godot'ya bağlandı.
- 8 mineral taşı Blender'da üretildi ve Godot'ya bağlandı.
- Uçan kırıntılar da Blender'da üretildi.

Hepsi gömülü, bake edilmiş PBR dokulu `.glb` dosyaları. Eski kodla üretilen kabuk, desen, taş ve kırıntı üreticileri silindi.

Kapsam dışına çıkılmadı. Şunlara dokunulmadı:
- tezgâh, mat, lamba, çekiç, keski, kasalar ve oda duvarları;
- `LAMP_*`, `TONEMAP_WHITE = 1.5` ve `EXPOSURE = 1.02`;
- WALK/BENCH;
- tatlı nokta, ıska ve bütünlük kuralları.

Ayıklama tepsisi (Paket 2) ve hangar (Paket 3) bu pakete girmedi. Tepsideki taşlar yalnızca yeni mineral modellerini kullanıyor.

## 1. Pikselleşmenin kök nedeni

Sorun üç şeyin birleşiminden çıkıyordu:
1. 3D kenar yumuşatma kapalıydı (`msaa_3d = 0`, varsayılan).
2. Kabuklar düz gölgeli, az üçgenli yüzeylerdi. Her üçgen ayrı bir köşe rengiyle hafifçe tonlanıyordu.
3. Desenler dokuda değil, kabuğun 0.8 mm üstünde yüzen ayrı ince poligon şeritlerindeydi:
   - damarlar 2–3 mm genişlikteydi;
   - benekler 2.4–4.2 mm yarıçaplıydı.

Bu şeritlerin ve yüz kenarlarının ekrandaki genişliği bir pikselin altına iniyordu. Mipmap'li doku olmadığı için süzülemiyorlardı. Sonuç merdiven kenarlar ve kıpırdayan kırık çizgilerdi.

Çözüm:
- Desenler artık mipmap'li dokuların içinde. Kabuk ve taşlar yumuşak gölgeli Blender modelleri.
- `project.godot`'ya şu ayarlar eklendi:
  - `anti_aliasing/quality/msaa_3d = 2` (4x);
  - `scaling_3d/scale = 1.0`;
  - `textures/default_filters/anisotropic_filtering_level = 4` (16x).
- İçe aktarılan malzemelere `Linear Mipmap Anisotropic` süzgeci uygulanıyor.

## 2. Blender hattı ve çalıştırma

Ortam:
- Blender 4.0.2, Ubuntu paketi. Kurulum: `bash tools/install-blender.sh`.
- Windows'ta `BLENDER_BIN` ortam değişkeni Blender'ın tam yolunu gösterebilir.

Komutlar:
- Kabuklar: `bash tools/blender/blender.sh tools/blender/build_geodes.py` → `assets/models/geodes/`
- Mineraller ve kırıntılar: `bash tools/blender/blender.sh tools/blender/build_minerals.py` → `assets/models/minerals/`, `assets/models/chips/`
- Seçenekler:
  - `-- --only <id>`: tek model üretir;
  - `-- --preview <klasör>`: 3 açılı önizleme çizer;
  - `-- --out <klasör>`: çıktıyı başka klasöre yazar.
- Sonra `godot --headless --path . --import` çalıştırılır.

### Kabuklar (`build_geodes.py`)

Her jeot tek kapalı geometri olarak kurulur ve ekvatorda temiz biçimde iki ayrı mesh'e ayrılır: `UpperHalf` ve `LowerHalf`.
- Pivot ekvatorun merkezi.
- Dış yarıçap `R0 = 0.063` m. Godot her jeotu kendi yarıçapına (0.058–0.068) ölçekler.
- Biçim: çukurlu, hafif yüzlü stilize kaya, 2 adımlı yuvarlatılmış dış kesik dudağı, düz mat iç oyuk.
- Kapalıyken iki dudak ekvatorda oyulmuş bir dikiş yivi oluşturuyor.

Desenler her doku pikselinin gerçek yüzey konumundan hesaplanıp bake ediliyor. Godot'daki `_dir()` eksen dönüşümü aynen kullanıldığı için tatlı noktalarla birebir hizalılar. Alt kapakta desen yok (`CAP_Y = -0.72`).

| Kabuk | Desen |
|---|---|
| `standart_gri` | Soluk `#A4A6AB` dikiş yivi. Tatlı parıltı bake edilmedi; Godot'daki `SEAM_SPOT` işaretçisi yivin önüne köprü gibi oturuyor. |
| `kumtasi_kehribar` | İki keskin oyma `#C29B5B` damar (±42°, 3.2 mm). Tam `KNOT_SPOT`'ta kesişiyorlar ve orada sığ bir düğüm çukuru var. Çukur bake edildiği için o kabuktaki çalışma zamanı düğüm yaması kaldırıldı. |
| `arduvaz_mavi` | 34 yuvarlak, yumuşak kenarlı `#7FA3B0` benek. Basamak izi yok. Gezen sıcak işaretçi `#F2CF6B` Godot'da kaldı. |
| `demir_murdum` | `VEIN_SPOT`'tan geçen 2.1 mm ince bakır-kırmızısı `#9E4B49` damar. Yakınlık yoklaması Godot'da kaldı. |

Bake ayrıntıları:
- Her kabukta iki yarı tek 1024² doku setini paylaşıyor: Albedo, Roughness ve Normal.
- Albedo sRGB; içinde tane, desen ve hafif AO var.
- Roughness Non-Color:
  - kabuk ortalaması 0.875 (0.85–0.92 aralığında);
  - damar ve dudak 0.78–0.84.
- Normal OpenGL tangent space.
- Specular 0.26.
- AO bake'inde üst yarı uzağa taşınıyor; böylece kapalı halin içi kararmıyor.

### Mineraller ve kırıntılar (`build_minerals.py`)

- Her taş tek parça, kendine özgü silüetli doğal bir örnek.
- Yatay yarıçap `R0 = 0.04` m; taban y = 0'da.
- Alt yüzü yuvarlak, bu yüzden açık kabuğun oyuğuna oturuyor.
- Kristal kümelerinde iki malzeme var:
  - parlak kristal: roughness kuvars 0.20, ametist/sitrin 0.22, yakut 0.18; specular 0.70;
  - mat ana kaya: roughness 0.86, specular 0.26.
- Kırıntılar: `Chip_A` ve `Chip_B`. Pahlı, mat ve nötr açık renkli. Godot onları kopyalanmış malzemede kabuk rengine boyuyor.

### Üçgen sayıları ve dokular

| Model | Üçgen | Doku |
|---|---|---|
| 4 kabuk (her biri) | 2592 (1296 üst + 1296 alt) | 1024² × 3 |
| `quartz`: süt beyazı sıcak, hiç `#FFFFFF` değil | 762 (506 kristal + 256 kaya) | 2 × 512² × 3 |
| `amethyst`: koyu sakin mor, yoğun küme | 1178 (922 + 256) | 2 × 512² × 3 |
| `citrine`: bal-kehribar, iri prizmalar | 800 (544 + 256) | 2 × 512² × 3 |
| `rose_quartz`: tozlu yumuşak pembe parça | 676 | 512² × 3 |
| `turquoise`: mumsu mat yumru, koyu ağ damarlar | 676 | 512² × 3 |
| `malachite`: katmanlı koyu yeşil, böbreğimsi kabarcıklar | 1176 | 512² × 3 |
| `lapis`: koyu lacivert, seyrek ince altın benekler | 624 | 512² × 3 |
| `ruby`: koyu kırmızı, düz başlı altıgen prizmalar, gri ana kaya | 892 (636 + 256) | 2 × 512² × 3 |
| kırıntılar | 126 + 124 | 256² × 3 |

`assets/models` toplamı yaklaşık 15 MB. Bunun yarısı `.glb`'ler, yarısı Godot'nun çıkardığı PNG'ler.

## 3. Godot entegrasyonu

Yeni yardımcı `scripts/station/geode_models.gd` (`GeodeModels`). Görevleri:
- Modelleri bir kez yükler.
- Gömülü malzemeyi olduğu gibi bırakır. Yalnızca glTF içe aktarıcısının düşürdüğü iki şeyi ayarlar:
  - `jk_specular` → `metallic_specular`;
  - anizotropik süzgeç.
- `material_override` kullanılmıyor.

`geode_bench.gd` değişiklikleri:
- Jeot, kabuğun `LowerHalf` ve `UpperHalf` mesh'leriyle kuruluyor. `Top/Mirror` ayna hilesi kalktı.
- Kabuk üçgenleri `.glb`'den okunuyor:
  - dış üçgenler: nişan, `_surface`, `_ray_geode`, çatlak çizgisi, `SCUFF` izi;
  - iç oyuk üçgenleri: taşın oturması;
  - dudak çevresi: çatlak bandı, dudak açılması ve iç parıltı.
- Bir ışın iki üçgenin tam ortak kenarına denk gelirse arada kaçıp kabuğun arka yüzüne çarpabiliyordu. Bunu önlemek için `_surface` ve tıklama ışını (`GeodeModels.shell_ray`) ışını 0.02 mm kaydırarak birkaç kez atıyor ve en yakın isabeti alıyor. Bu durum ilk CI çalışmasında rastgele jeot boyutuyla ortaya çıktı ve düzeltildi.
- Tıklama küresi (0.13 m) değişmedi.

Çalışma zamanı efektleri yalnızca kopyalanmış malzemede uygulanıyor, dokular korunuyor:
- `catlak` kalitesi:
  - roughness haritasının ortalaması tam +0.18 artıyor (çarpan `(ort + 0.18) / ort` olarak ayarlanıyor);
  - albedo %8 koyulaşıyor.
- Bu kopyalar taş silinene kadar taşın meta verisinde tutuluyor. Böylece serbest bırakma sırasındaki "material is null" uyarısı da çıkmıyor.
- İç parıltı (`max_hits - 1`), `SCUFF` iki katmanlı ıska izi ve kıvılcımlar aynen çalışıyor.

Diğer değişiklikler:
- Sıradaki kapalı jeotlar kendi `.glb` kabuklarını gösteriyor.
- Tezgâhtaki iki süs açık jeot (`BenchProps.geode_half`) artık yeni kabuğun `LowerHalf`'ı ile içine oturtulmuş mineral `.glb`'si. İlkel kopya kalmadı.
- Silinenler:
  - `MeshKit.geode_half`, `geode_rim`, `_geode_rings`, `geode_inner_tris`, `geode_outer_tris`;
  - `GeodeBench._decorate`, `_vein`;
  - `minerals.gd` içindeki tüm şekil ve doku üreticileri.
- `StationMats.stone()` ve `faceted_rock` duruyor. Hâlâ ay, cevher kutusu ve süs kayası onları kullanıyor (Paket 3–4).

İçe aktarma ayarları:
- Dokular `.glb`'den PNG olarak çıkarılıyor:
  - kayıpsız sıkıştırma (`compress/mode = 0`);
  - mipmap açık;
  - `detect_3d/compress_to = 0`, yani editör onları kendiliğinden kayıplı biçime çevirmiyor.
- Roughness ve Normal dokuları Godot'da doğrusal okunuyor.
- `.glb.import` dosyalarında `meshes/generate_lods = false`. Silüet ve nişan üçgenleri uzaktan da aynı kalıyor.
- Not: kayıpsız dokular bellekte yer kaplar (tüm modeller birlikte yaklaşık 110 MB VRAM). Telefonda sıkıntı çıkarsa yalnızca `.import` ayarıyla yüksek kaliteli VRAM sıkıştırmasına (BPTC/ASTC) geçilebilir.

## 4. Testler

Sonuç: 34 test ve 120 karelik açılış testi geçti.
- Önceki 30 testin davranışı korundu.
- Eski köşe rengi ve `geode_inner_tris` denetimleri `.glb` dokusu ve mesh'iyle değiştirildi.

Yeni `tests/test_models.gd` (4 test) şunları deniyor:
- 4 kabuk iki yarı olarak yükleniyor ve ekvatorda bölünmüş:
  - üst yarı y ≥ 0, alt yarı y ≤ 0;
  - pivot merkezde;
  - üçgen sayısı 1500–2800;
  - 1024² Albedo/Roughness/Normal dokular var, mipmap'li;
  - specular 0.26, anizotropik süzgeç.
- 8 mineral (600–1400 üçgen, 512² dokular, taban y = 0) ve 2 kırıntı yükleniyor.
- Işın ve yüzey hesabı `.glb` üçgenlerinden yapılıyor ve iki yol aynı noktayı buluyor:
  - `_surface` (merkeze doğru giden ışın);
  - `_ray_geode` (tıklama ışını).
- Dudak çevresi dışarıda.
- Taş alt yarının oyuğuna dokunuyor: delmiyor, kenarı aşmıyor.
- Süs jeotları yeni kabuk ve mineral modellerini kullanıyor.

Ayrıca:
- Güncellenen `catlak` testi şunu doğruluyor: dokular aynı nesne, ortalama roughness tam +0.18.
- `SCUFF` testi dört yeni kabukta izin 0.4–3 mm dışarıda durduğunu, iki katmanlı ve mat olduğunu doğruluyor.
- Blender duman testi (`common.py --selftest`) de geçiyor.

## 5. Görseller

Sahibine ayrıca gönderildi:
- BENCH yakın çekim, önce/sonra, 4 kabuk:
  - kumtaşı lamba altında;
  - her kabukta bir ıska izi;
  - koyu kabuklarda iz açıkça okunuyor.
- Açılmış 8 taş.

## 6. Sıradaki adım için not

- Kabukların silüeti şimdilik her kabuk türü için tek model. İstenirse aynı betikle her türe 2–3 varyant eklenebilir (desenler yine tatlı noktalarla hizalı kalır).
- Paket 2'de tezgâh ve eşyaları aynı hatla gelecek. Ayıklama tepsisi ayrı satın alınabilir bir yükseltme olarak kendi `.glb`'siyle eklenecek.
