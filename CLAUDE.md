# CLAUDE.md

Bu dosya bu repoda çalışan her Claude Code oturumu için talimattır. Sahibi Türkçe konuşur, teknik biri değil; sohbette Türkçe ve sade yaz. Kod ve komutlar İngilizce kalır.

## Proje

- Godot 4.8 oyunu "Jeot Kırıcı" (repo: `elma4224/ELMA-OYUN`): istasyon atölyesinde tezgâhta jeot kırma. Ana sahne `scenes/workshop_room.tscn`; oyun yürüme (WALK) modunda açılır. Ürün ve tasarım notları: `PRODUCT.md`, `docs/gemini-tasarim-ozeti.md`; Gemini görev raporları `docs/gemini-raporlari/`.
- Godot sürümü sabit: `4.8-stable` (`godot --version` -> `4.8.stable.official.6b1d9928d`). Sürümü değiştirme.
- Oyun/pencere adı `Jeot Kırıcı` (`application/config/name`, dışa aktarmadaki görünen adlar). Repo adı, Android paket adı `com.elma4224.elmaoyun` ve çıktı dosya adı `ElmaOyun` eski adla kalır. Paket adını değiştirme: telefondaki kurulu oyun güncellenemez olur.
- Pencere 1280x720, `stretch/mode=canvas_items`, `aspect=expand`; renderer `mobile`.

## Görsel ve malzeme hattı: yalnızca Blender → .glb → Godot (kalıcı kural)

Görev 4/4 (commit `9049323`, rapor-06) referans sürümdür. O sürümden sonra eklenen ya da yenilenen her 3D görsel varlık ve her yüzey malzemesi **yalnızca Blender'da (4.x `bpy`)** üretilir ve Godot'ya gömülü PBR dokulu `.glb` olarak girer. Bu kural mimariyi de kapsar (B seçeneği): duvar panelleri, süpürgelik, köşe dikmeleri, tonozlu tavan kaburgaları, zemin karoları, tavan panelleri, gömülü ışık yuvaları, borular, gezer vinç rayı, lumboz ve gözlem penceresi çerçeveleri, hava kilidi kapısı.

**Yasak (yeni iş için):**
- GDScript'te ilkel şekillerle (`BoxMesh`, `CylinderMesh`, `SphereMesh`, `SurfaceTool` kutuları, `MeshKit.chamfer_box` vb.) eşya, mobilya ya da oda yapmak.
- Kodla düz `StandardMaterial3D` yazmak (`albedo_color`, sabit `roughness`).
- `.glb` modelin üstüne `material_override` ile dokuyu ezen düz malzeme koymak.

Eski kodla üretilen görseller (`mesh_kit.gd`, `room_parts.gd`, `workshop_room.gd`, `station_mats.gd`, `bench_props.gd`, `workbench.gd`, `minerals.gd`, `geode_bench.gd` kabuk ve desenleri) yerlerine onaylı `.glb` gelip testler geçtikçe paket paket emekli edilir. Sıra ve eşleştirme: `docs/blender-devir-tablosu.md`. Bir paket onaylanmadan eski kodu silme.

**A) Geometri**
- Keskin ilkel kutu ve silindir yasak. `Bevel` (2–3 segment) ile `Weighted Normal` kullan; yuvarlak ve organik formlarda `Subdivision Surface` ile `Shade Smooth`.
- Gerçek metre ölçeği, glTF `Y-up`, uygulanmış ölçek ve dönüş, temiz ASCII mesh ve düğüm adları (`.001` yok).
- Pivot:
  - zemine ya da masaya oturan eşya ve mimari modülde taban-orta (Blender `z = 0` → Godot `y = 0`);
  - ikiye bölünen jeotlarda dış kürenin ekvator merkezi.
- Mimari modüller `0.72 m` ızgaraya tam oturur; boşluk ve Z-fighting olmaz.
- Uzaylı tüccarlar `bpy` ile çizilmez. Dışarıdan gelen `.glb` Blender'da ölçek, pivot ve renk açısından temizlenip alınır.

**B) Malzeme ve bake**
- Renk, mikro doku, pürüzlülük değişimi, fırçalanmış metal yönü, cavity/AO, damar, benek ve derzler Blender'da `Principled BSDF` ile hazırlanır, PNG'ye bake edilip `.glb` içine gömülür (`export_format='GLB'`, `export_materials='EXPORT'`).
- Kanallar:
  - Albedo: sRGB, AO içine çarpılmış;
  - Roughness: Non-Color;
  - Normal: OpenGL tangent space, Non-Color;
  - gerekirse Metallic ve düşük enerjili Emission maskesi (LED, durum ışığı).
- UV'ler çakışmaz; bake margin'i 8–16 px.
- Doku boyutu:
  - jeot ve kahraman eşyalar 1024², keskin damar ya da yazıt varsa 2048²;
  - mimari modüller tutarlı texel yoğunluğuyla 1024² ya da 2048².
- Palet: saf `#FFFFFF`, saf `#000000` ve neon yok (`docs/gemini-tasarim-ozeti.md`). Albedo 0.03–0.96 aralığına kırpılır.
- Başlangıç değerleri (Görev 4/4'te ölçülüp onaylandı; `tools/blender/common.py` `MATS`):

| Yüzey | Roughness (mikro aralık) | Diğer |
|---|---|---|
| polimer, tezgâh, kasalar | ~0.82 (0.78–0.86) | specular 0.26 |
| çalışma matı kauçuğu | ~0.90 (0.88–0.92) | specular 0.26 |
| jeot kabukları | ~0.88 (0.85–0.92); damar ve kenar 0.78–0.85 | specular 0.26 |
| duvar, zemin, tavan | ~0.86 (0.82–0.90) | specular 0.26 |
| kristal yüzler | ametist ve sitrin ~0.22, kuvars ~0.20, yakut ~0.18 | specular 0.70 |
| fırçalanmış metal | 0.32–0.48 | metallic ~0.80 |

- Specular notu: Godot glTF içindeki `KHR_materials_specular`'ı okumuyor, `metallic_specular` 0.5 kalıyor. Bu yüzden `common.py` onaylı değeri malzeme "extra"sı olarak da yazar (`jk_specular`). Godot bunu malzemenin `extras` metadata'sında tutar. Paket 1'de içe aktarılan malzemeye yalnızca bu değeri uygulayan küçük bir yardımcı eklenecek; dokuya dokunmaz.

**C) Godot içe aktarma ve netlik**
- Godot `.glb` içindeki gömülü PBR malzemeyi doğrudan kullanır.
- Doku içe aktarma: mipmap açık, `Linear Mipmap Anisotropic` filtre, ince damar ve yazıtta blok izi bırakmayan yüksek kaliteli sıkıştırma; Roughness ve Normal kanalları Linear/Non-Color.
- Masaüstü netliği (Paket 1'de, headless testleri bozmadan): `msaa_3d = 2` (4x), `scaling_3d/scale = 1.0`, yüksek anizotropi.

**Godot'da kalanlar (motor ve oyun katmanı)**
- Oyun mantığı ve durum makineleri: `geode_bench.gd`, `workshop_player.gd`, `workshop_hud.gd`, ileride ekonomi, envanter ve tüccar.
- Fizik ve çarpışma kutuları, tıklama küreleri.
- Yalnızca çalışma zamanı efektleri:
  - `catlak` kalitesi: `duplicate()` edilmiş malzemede dokuyu ezmeden roughness +0.18 ve hafif koyulaşma;
  - açılmadan bir önceki vuruştaki iç parıltı;
  - tatlı nokta işaretçisi;
  - çatlak bandı;
  - iki katmanlı `SCUFF_*` ıska izi;
  - kırıntı, kıvılcım ve toz.
- Sahne ışıkları ve ton eşleme (`LAMP_*`, `TONEMAP_WHITE = 1.5`, `EXPOSURE = 1.02`), uzay arka planı, sesler (`geode_sfx.gd`).
- `project.godot`: ana sahne `res://scenes/workshop_room.tscn`, başlık `Jeot Kırıcı`; tüm otomatik testler.

**Geçiş sırası**
- Adım 0: kural, Blender, `common.py`, devir tablosu (bitti).
- Paket 1: 4 jeot kabuğu (ayrı `UpperHalf`/`LowerHalf`; `SEAM_SPOT`/`KNOT_SPOT`/`VEIN_SPOT` hizalı; tıklama küresi ve oyuk ölçüsü aynı), 8 tek parça mineral ve uçan kırıntılar (bitti, rapor-07).
  - Modeller `assets/models/{geodes,minerals,chips}/`. Godot tarafı `scripts/station/geode_models.gd` (`GeodeModels`): yükler, `jk_specular`'ı ve anizotropik süzgeci uygular, kabuk üçgenlerini (nişan, iz, oturma) okur.
  - Kabuk `R0 = 0.063` m'de modellenir, Godot yarıçapa göre ölçekler; mineral `R0 = 0.04` m, kırıntı `0.01` m.
  - Yeniden üretmek: `bash tools/blender/blender.sh tools/blender/build_geodes.py` ve `... build_minerals.py` (`-- --only <id>`, `-- --preview <klasör>`), sonra `godot --headless --path . --import`.
  - İçe aktarma: dokular `.glb`'den çıkarılır (`*_albedo/_roughness/_normal.png`), mipmap açık, `detect_3d/compress_to=0`; `.glb.import`'ta `meshes/generate_lods=false`. Paket 3'ten beri VRAM sıkıştırmalı (aşağıda). Yeni bir `.glb` eklenince `fix-imports.sh` bu ayarları onun `.import` dosyalarına yazar.
- Paket 2: tezgâh (1.6 × 0.8 m) ve üstündekiler, ayrı ayıklama tepsisi ve çatlak hileleri posteri (bitti, rapor-08).
  - Modeller `assets/models/bench/` (`workbench`, `work_mat`, `desk_lamp`, `hammer`, `chisel`) ve `assets/models/props/` (`sorting_tray`, `crack_guide_poster`); betik `tools/blender/build_workbench.py` (`-- --only <ad>`).
  - Godot tarafı `scripts/station/glb_models.gd` (`GlbModels`): her `.glb`'yi bir kez yükler, `jk_specular`'ı ve anizotropik süzgeci uygular. `GeodeModels` de bunu kullanır.
  - Ölçüler ve orijinler eski kodla aynı: tezgâh üstü `0.92` m, mat `12` mm, çekiç ve keski `HAMMER_FACE/GRIP`, `CHISEL_TIP/BUTT`. Lamba ışığı (`SpotLight3D`, `LAMP_*`) kodda kalır, `Head` düğümünde abajurun içindedir.
  - Tepsi tezgâhtan ayrı düğümdür (ileride satın alınacak); poster `Workbench` düğümünün çocuğudur, tezgâhla birlikte taşınır.
  - Kabuklar Paket 2'de fasetli/çukurlu kayaya çevrildi (`build_geodes.py` `SHAPES`: `facets`, `cut`, `ridge`, `dimple`). Keski, çukurda bıçağı taşa girmesin diye vuruşta normal yönünde kaldırılır (`GeodeBench.CHISEL_PROBE`).
  - Yeni `.glb`'den sonra: `godot --headless --path . --import`, `bash tools/blender/fix-imports.sh`, tekrar `--import`.
- Paket 3: yeni hangar mimarisi (14.40 × 11.52 × 4.80 m) ve VRAM sıkıştırması (bitti, rapor-09).
  - Modeller `assets/models/hangar/` (11 `.glb`: duvar, zemin, tavan, kaburga, metal, açıklık kitleri; `airlock_door`, `hangar_glass`, `floor_lines`, `space_backdrop`, `moon`). Bir kit birçok modülü tek atlas dokusunda tutar; betik `tools/blender/build_hangar.py` (`-- --only <ad,ad>`, `-- --preview <klasör>`), parçaları `build_workbench.py`'den alır.
  - Godot tarafı `scripts/station/hangar.gd` (`Hangar`): modülleri `0.72` m ızgarasına dizer, ölçü ve yerleşim sabitleri burada (`HALL_*`, `WINDOWS`, `PORTHOLE`, `DOOR_*`, `ALCOVES`, `*_CLEAR`). Hangar modülleri gölge atmaz. Çarpışmalar, ışıklar, geçici kasalar ve `SPAWN` `workshop_room.gd`'de.
  - Eski oda (`_build_shell`, `_build_wall_props`, `RoomParts` duvar/lumboz/boru/raf/kapı, `StationMats` duvar/cam/uyarı malzemeleri) silindi; duvar rafı ve kavanozlar Paket 4'e kadar sahnede yok.
  - Doku sıkıştırması `tools/blender/fix-imports.sh`'de: albedo/roughness/emission `compress/mode=2` + `high_quality=true` (masaüstü BC7, mobil ASTC 4×4), normal haritaları `mode=2` + `normal_map=1` (masaüstü BC5/RGTC, mobil ETC2 RG11). Blok izi çıkan bir doku olursa yolunu `tools/blender/lossless-textures.txt`'ye yaz, kayıpsız kalır (şimdilik boş).
  - Konteynerde BC7 dokular CPU'da açıldığı için ekranlı çekimler yavaştır (4 kare ~8 dk); headless testler etkilenmez.
- Paket 4: hangar eşyaları ve ileriki varlıklar.

**Komutlar**
- `bash tools/install-blender.sh`: Blender'ı kurar (Ubuntu paketi, 4.0.x) ve glTF dışa aktarıcısının istediği `python3-numpy`'yi ekler. Tekrar çalıştırmak güvenlidir.
  - Bulut konteyneri her oturumda sıfırdan gelir; Blender gerekiyorsa önce bunu çalıştır.
- `bash tools/blender/blender.sh <betik.py> [-- argümanlar]`: betiği headless çalıştırır; betik hata verirse sıfırdan farklı kodla çıkar.
  - Blender'ı önce `$BLENDER_BIN`'de, yoksa `PATH`'te arar; 4.x altını reddeder.
  - Sahibin Windows'unda `BLENDER_BIN` Blender'ın tam yolu olabilir.
- `bash tools/blender/blender.sh tools/blender/common.py -- --selftest`: duman testi. Geçici klasörde pahlı küp, bake, `.glb` ve önizleme yapıp denetler; repoya dosya bırakmaz. `--keep <klasör>` çıktıyı saklar. `-- --dry-run` yalnızca yükler.
- Konteyner uyarısı (hata değil): Ubuntu Blender'ında OpenImageDenoise yok. `common.py` gürültü gidermeyi kapatır; açık kalırsa bake'ler boş çıkar.
- Bilinen tuzak: Blender 4.0'ın `ROUGHNESS` bake geçişi girişteki değeri vermiyor (0.82 → 0.34). `common.py` roughness ve metallic'i Emission üzerinden bake eder; bunu değiştirme.

## Dizin düzeni

- `project.godot`, `export_presets.cfg` - proje ve dışa aktarma ayarları (Windows Desktop, Linux, Android).
- `scenes/`, `scripts/` - oyun sahneleri ve GDScript.
- `tests/` - testler. `tests/run_tests.gd` çalıştırıcıdır; `tests/fixtures/failing/` çalıştırıcının hata yakalamasını denemek için kasıtlı başarısız testtir (normal taramaya girmez).
- `tools/` - betikler (aşağıda). `tools/blender/` - Blender varlık betikleri ve ortak modül `common.py` (`build_geodes.py`, `build_minerals.py`, `build_workbench.py`, `build_hangar.py`, içe aktarma ve sıkıştırma ayarları için `fix-imports.sh` ile `lossless-textures.txt`).
- `assets/models/` - Blender'dan gelen `.glb` modeller ve çıkarılmış dokuları (`geodes/`, `minerals/`, `chips/`, `bench/`, `props/`, `hangar/`).
- `.mcp.json`, `.claude/settings.json` - `godot` MCP sunucusu tanımı ve onayı.
- `.github/workflows/build.yml` - CI.
- `docs/superpowers/{specs,plans}/` - altyapı tasarımı ve planı.

## Komutlar

Hepsi repo kökünden çalışır.

- `bash tools/install-godot.sh` - Godot 4.8 ve export şablonlarını kurar/yeniler (`/opt/godot`, `godot` komutu `/usr/local/bin`'e bağlanır). Tekrar çalıştırmak güvenlidir; kuruluysa (editör + 10 şablon dosyasının hepsi yerinde ve boş değilse) hiçbir şey indirmez, biri eksikse yeniden kurar. İlk kurulum yaklaşık 1 dakika sürer. Godot yoksa ilk iş bu.
- `bash tools/run-tests.sh` - testleri headless çalıştırır. Şu durumlarda sıfırdan farklı kodla çıkar: başarısız test, hiç test bulunamaması, herhangi bir GDScript betik/ayrıştırma hatası. Testlerden sonra bir açılış testi (boot test) yapar: oyunu (ana sahne, yani atölye) `godot --headless --path . --quit-after 120` ile 120 kare çalıştırır; çıktıda `SCRIPT ERROR`, `Parse Error` ya da `Failed to load` varsa başarısız olur (Godot bu durumda bile 0 ile çıktığı için çıktıya bakılır). Böylece `_ready()`/`_process()` içindeki hatalar da yakalanır. İsteğe bağlı: `bash tools/run-tests.sh --dir=res://tests/fixtures/failing` gibi başka klasör verilebilir.
- `bash tools/export.sh "<Windows Desktop|Linux|Android>" <debug|release>` - `build/` altına dışa aktarır (`build/windows/ElmaOyun.exe`, `build/linux/ElmaOyun.x86_64`, `build/android/ElmaOyun.apk`). Çıktı boşsa hata verir.
  - Windows ve Linux konteynerde yerelde derlenir.
  - Android yalnızca CI'da derlenir (Android SDK adreslerine konteynerden erişilemiyor).
  - Android release imzası için `GODOT_ANDROID_KEYSTORE_RELEASE_*` gerekir; henüz kurulu DEĞİL. CI Android'i debug olarak dışa aktarır.
- `python3 -I tools/mcp_smoke.py` - MCP uçtan uca duman testi (sarmalayıcı -> `run_project` -> `take_screenshot` -> `stop_project`).
- `tools/ci-run-annotated.sh <komut> [argümanlar]` - CI yardımcısı: komutu çalıştırır, başarısız olursa çıktının son 40 satırını GitHub Actions hata notu (annotation) olarak yazar; böylece hata, günlük indirmeden API'den okunabilir.

### Test yazma

- Test dosyası `tests/test_*.gd`, `extends RefCounted`; test metodu `test_*() -> bool`.
- Yalnızca tam olarak `true` döndüren test geçer. `false`, `null` (çalışma hatası) ya da başka değer başarısızdır.
- Testler canlı sahne ağacında çalışır (fizik, `_ready`, tween çalışır). Test `await` ile kare bekleyebilir (ör. `await tree.physics_frame`); çalıştırıcı bekler. 60 saniyede bitmeyen test `TIMEOUT` ile başarısız sayılır; tüm çalıştırma 900 saniyede kesilir.
- `tests/` taraması özyinelemeli DEĞİL; alt klasörlerdeki testler çalışmaz.
- Her `.gd` betiği derlenebilmeli; çalıştırıcı projedeki tüm betikleri derleme denetiminden geçirir. `@abstract` sınıflar örneklenemez ama geçerlidir; denetim bunları kabul eder (`can_instantiate() or is_abstract()`).

## Değişiklikten sonra görsel kontrol (MCP)

`.mcp.json` içindeki `godot` sunucusu (`godot-mcp-runtime@4.0.1`, `tools/godot-mcp.sh` ile; `DISPLAY` yoksa ve çalışan bir Xvfb süreci yoksa eski `/tmp/.X99-lock` ve `/tmp/.X11-unix/X99` dosyalarını silip `Xvfb :99` başlatır, sonra soketi bekler). Oyunu etkileyen her değişiklikten sonra:

1. `run_project` (`projectPath` = repo kökü)
2. `take_screenshot` - sonuçtaki `likelyBlank` değerine bak ve görüntüye gerçekten bak
3. `stop_project`

`godot` sunucusu oturumda görünmezse, oturumun proje MCP sunucularını onaylaması / yeniden başlatılması gerekebilir.

## Konteynerde beklenen uyarılar (hata değil)

- "mobile" renderer OpenGL'e (gl_compatibility) düşer ve bir Vulkan hata satırı basar.
- Ses sürücüsü dummy'ye düşer.

## CI ve yayın

- `main`'e her push `.github/workflows/build.yml` çalıştırır: testler (açılış testi dahil), üç dışa aktarma (Windows, Linux, Android debug), dışa aktarılan Linux oyununun headless açılış testi ve `son-surum` ön sürümünün (prerelease) `ElmaOyun-windows.zip`, `ElmaOyun-linux.zip`, `ElmaOyun.apk` ile güncellenmesi. Çalışmalar sabit `son-surum` concurrency grubunda sıraya girer; yayın adımı yalnızca `main`'de çalışır.
- Yayın yerinde güncellenir (silinip yeniden oluşturulmaz): dosyalar `--clobber` ile değiştirilir, etiket yeni commit'e taşınır, notlar düzenlenir. Bunun için repo ayarlarındaki "immutable releases" (değiştirilemez sürümler) KAPALI kalmalı; açılırsa güncelleme başarısız olur.
- İndirme sayfası: https://github.com/elma4224/ELMA-OYUN/releases/tag/son-surum
- Konteynerdeki `gh` belirteci geçersiz; yerelde `gh` kullanma. API'yi kimlik doğrulamasız `curl` ile oku (saatte en fazla 60 istek; 60-120 saniyede bir yokla).
- Push'tan sonra mutlaka kontrol et:
  1. Son çalışma: `curl -s "https://api.github.com/repos/elma4224/ELMA-OYUN/actions/runs?per_page=1"` -> `head_sha` senin commit'in mi, `status`/`conclusion` ne.
  2. Adımlar: `curl -s https://api.github.com/repos/elma4224/ELMA-OYUN/actions/runs/<run_id>/jobs` -> hangi adım başarısız.
  3. Hata/bilgi notları: `curl -s https://api.github.com/repos/elma4224/ELMA-OYUN/check-runs/<job_id>/annotations` (`ci-run-annotated.sh` hataları ve anahtar/etiket notları burada).
  4. `son-surum` senin commit'ine taşındı mı: `curl -s https://api.github.com/repos/elma4224/ELMA-OYUN/git/refs/tags/son-surum` -> `object.sha`.
- Android imzası: debug anahtarı (keystore) CI önbelleğinde (`actions/cache`, anahtar `android-debug-keystore-v1`) saklanır, repoda değildir; yalnızca önbellekte yoksa yeni üretilir. Sürüm kodu `github.run_number`'dan gelir (her derleme daha yüksek). Bu yüzden yeni APK eskisinin üzerine kurulur, kayıtlı veri kalır. GitHub 7 günden uzun kullanılmayan önbelleği siler; o zaman yeni anahtar üretilir ve telefonda bir kez eski uygulamayı kaldırmak gerekir (kayıtlı veri gider). Notlarda `Android keystore` notu `cache-hit` ve SHA256 parmak izini gösterir.

## Kurallar

- Doğrudan `main`'e gönder (sahibinin talimatı); Pull Request açma. Gönderim: `git -c push.negotiate=true push origin main`. `push.negotiate=true` gerekli: oturumun git vekili üzerinden sığ (shallow) klonda git, sunucuda olan commit'leri bilmeden tüm ağacı yeniden yüklemeye çalışır ve HTTP 413 alabilir; negotiate ortak commit'leri bulup yalnızca yenileri gönderir.
- Testler geçmeden gönderme: önce `bash tools/run-tests.sh`.
- Commit mesajı oturumun verdiği ek satırlarla biter (Co-Authored-By ve Claude-Session).
- `.godot/`, `build/`, `.mcp/` git'e girmez (`.gitignore`'da).
- Repoya sır (parola, imza anahtarı, keystore) koyma. İmza bilgileri yalnızca GitHub Secrets / ortam değişkeni olabilir.
