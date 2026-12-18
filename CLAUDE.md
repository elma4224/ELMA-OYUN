# CLAUDE.md

Bu dosya bu repoda çalışan her Claude Code oturumu için talimattır. Sahibi Türkçe konuşur, teknik biri değil; sohbette Türkçe ve sade yaz. Kod ve komutlar İngilizce kalır.

## Proje

- Godot 4.8 oyun projesi (repo: `elma4224/ELMA-OYUN`). Oyunun türü ve hikayesi henüz belli değil; `scenes/main.tscn` yer tutucudur ve "Elma Oyun" yazısını gösterir.
- Godot sürümü sabit: `4.8-stable` (`godot --version` -> `4.8.stable.official.6b1d9928d`). Sürümü değiştirme.
- Proje adı geçici: `Elma Oyun`. Android paket adı `com.elma4224.elmaoyun`, çıktı dosya adı `ElmaOyun`.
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

- `bash tools/install-godot.sh` - Godot 4.8 ve export şablonlarını kurar/yeniler (`/opt/godot`, `godot` komutu `/usr/local/bin`'e bağlanır). Tekrar çalıştırmak güvenlidir; kuruluysa hiçbir şey indirmez. İlk kurulum yaklaşık 1 dakika sürer. Godot yoksa ilk iş bu.
- `bash tools/run-tests.sh` - testleri headless çalıştırır. Şu durumlarda sıfırdan farklı kodla çıkar: başarısız test, hiç test bulunamaması, herhangi bir GDScript betik/ayrıştırma hatası. İsteğe bağlı: `bash tools/run-tests.sh --dir=res://tests/fixtures/failing` gibi başka klasör verilebilir.
- `bash tools/export.sh "<Windows Desktop|Linux|Android>" <debug|release>` - `build/` altına dışa aktarır (`build/windows/ElmaOyun.exe`, `build/linux/ElmaOyun.x86_64`, `build/android/ElmaOyun.apk`). Çıktı boşsa hata verir.
  - Windows ve Linux konteynerde yerelde derlenir.
  - Android yalnızca CI'da derlenir (Android SDK adreslerine konteynerden erişilemiyor).
  - Android release imzası için `GODOT_ANDROID_KEYSTORE_RELEASE_*` gerekir; henüz kurulu DEĞİL. CI Android'i debug olarak dışa aktarır.
- `python3 -I tools/mcp_smoke.py` - MCP uçtan uca duman testi (sarmalayıcı -> `run_project` -> `take_screenshot` -> `stop_project`).

### Test yazma

- Test dosyası `tests/test_*.gd`, `extends RefCounted`; test metodu `test_*() -> bool`.
- Yalnızca tam olarak `true` döndüren test geçer. `false`, `null` (çalışma hatası) ya da başka değer başarısızdır.
- `tests/` taraması özyinelemeli DEĞİL; alt klasörlerdeki testler çalışmaz.
- Her `.gd` betiği derlenebilmeli; çalıştırıcı projedeki tüm betikleri derleme denetiminden geçirir.

## Değişiklikten sonra görsel kontrol (MCP)

`.mcp.json` içindeki `godot` sunucusu (`godot-mcp-runtime@4.0.1`, `tools/godot-mcp.sh` ile; `DISPLAY` yoksa `Xvfb :99` başlatır). Oyunu etkileyen her değişiklikten sonra:

1. `run_project` (`projectPath` = repo kökü)
2. `take_screenshot` - sonuçtaki `likelyBlank` değerine bak ve görüntüye gerçekten bak
3. `stop_project`

`godot` sunucusu oturumda görünmezse, oturumun proje MCP sunucularını onaylaması / yeniden başlatılması gerekebilir.

## Konteynerde beklenen uyarılar (hata değil)

- "mobile" renderer OpenGL'e (gl_compatibility) düşer ve bir Vulkan hata satırı basar.
- Ses sürücüsü dummy'ye düşer.

## CI ve yayın

- `main`'e her push `.github/workflows/build.yml` çalıştırır: testler, üç dışa aktarma (Windows, Linux, Android debug) ve `son-surum` ön sürümünü (prerelease) `ElmaOyun-windows.zip`, `ElmaOyun-linux.zip`, `ElmaOyun.apk` ile yeniler.
- İndirme sayfası: https://github.com/elma4224/ELMA-OYUN/releases/tag/son-surum
- Durumu kimlik doğrulamasız oku: `curl -s https://api.github.com/repos/elma4224/ELMA-OYUN/actions/runs?per_page=1`. Konteynerdeki `gh` belirteci geçersiz; yerelde `gh` kullanma.
- Android: her CI derlemesi yeni bir debug anahtarı kullanır, bu yüzden telefonda eski uygulama silinmeden yenisi kurulmaz (kayıtlı veri gider). Sahibine bunu hatırlat.

## Kurallar

- Doğrudan `main`'e gönder (sahibinin talimatı); Pull Request açma. Gönderim: `git -c push.negotiate=true push origin main`.
- Testler geçmeden gönderme: önce `bash tools/run-tests.sh`.
- Commit mesajı oturumun verdiği ek satırlarla biter (Co-Authored-By ve Claude-Session).
- `.godot/`, `build/`, `.mcp/` git'e girmez (`.gitignore`'da).
- Repoya sır (parola, imza anahtarı, keystore) koyma. İmza bilgileri yalnızca GitHub Secrets / ortam değişkeni olabilir.
