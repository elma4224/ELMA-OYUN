# CLAUDE.md

Bu dosya bu repoda çalışan her Claude Code oturumu için talimattır. Sahibi Türkçe konuşur, teknik biri değil; sohbette Türkçe ve sade yaz. Kod ve komutlar İngilizce kalır.

## Proje

- Godot 4.8 oyunu "Jeot Kırıcı" (repo: `elma4224/ELMA-OYUN`): istasyon atölyesinde tezgâhta jeot kırma. Ana sahne `scenes/workshop_room.tscn`; oyun yürüme (WALK) modunda açılır. Ürün ve tasarım notları: `PRODUCT.md`, `docs/gemini-tasarim-ozeti.md`; Gemini görev raporları `docs/gemini-raporlari/`.
- Godot sürümü sabit: `4.8-stable` (`godot --version` -> `4.8.stable.official.6b1d9928d`). Sürümü değiştirme.
- Oyun/pencere adı `Jeot Kırıcı` (`application/config/name`, dışa aktarmadaki görünen adlar). Repo adı, Android paket adı `com.elma4224.elmaoyun` ve çıktı dosya adı `ElmaOyun` eski adla kalır. Paket adını değiştirme: telefondaki kurulu oyun güncellenemez olur.
- Pencere 1280x720, `stretch/mode=canvas_items`, `aspect=expand`; renderer `mobile`.

## Dizin düzeni

- `project.godot`, `export_presets.cfg` - proje ve dışa aktarma ayarları (Windows Desktop, Linux, Android).
- `scenes/`, `scripts/` - oyun sahneleri ve GDScript.
- `tests/` - testler. `tests/run_tests.gd` çalıştırıcıdır; `tests/fixtures/failing/` çalıştırıcının hata yakalamasını denemek için kasıtlı başarısız testtir (normal taramaya girmez).
- `tools/` - betikler (aşağıda).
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
