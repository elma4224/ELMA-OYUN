# Oyun Geliştirme Altyapısı — Uygulama Planı

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Amaç:** Her bulut oturumunun Godot 4.8 hazır açıldığı, Claude'un oyunu çalıştırıp ekran görüntüsüyle kontrol edebildiği ve her gönderimde Windows/Linux/Android sürümlerinin otomatik çıktığı bir altyapı kurmak.

**Mimari:** Tek repo (`elma4224/elma-oyun`), kökte bir Godot 4.8 projesi. `tools/install-godot.sh` hem bulut ortamının kurulum betiğinde hem GitHub Actions'ta kullanılır. MCP olarak `godot-mcp-runtime`, sanal ekran (Xvfb) üstünde bir sarmalayıcı betikle çalışır. Derlemeler GitHub Actions'ta yapılır ve `son-surum` adlı sabit bir GitHub sürüm sayfasına konur.

**Teknoloji:** Godot 4.8-stable (GDScript), godot-mcp-runtime 4.0.1 (Node 22), Bash, Python 3 (yalnızca test betiği), GitHub Actions.

**Spec:** `docs/superpowers/specs/2026-12-18-oyun-altyapisi-design.md`

## Global Constraints

- Godot sürümü: `4.8-stable`; `godot --version` çıktısı `4.8.stable.official.6b1d9928d`.
- İndirme adresleri: `https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip` ve `.../Godot_v4.8-stable_export_templates.tpz` (1,35 GB).
- Şablonlardan yalnızca şunlar tutulur: `version.txt`, `icudt_godot.dat`, `windows_{debug,release}_x86_64.exe`, `windows_{debug,release}_x86_64_console.exe`, `linux_{debug,release}.x86_64`, `android_{debug,release}.apk`. Hedef klasör: `~/.local/share/godot/export_templates/4.8.stable/`.
- MCP: `godot-mcp-runtime@4.0.1`, sürüm sabitlenir (`@latest` yok).
- Proje adı (geçici): `Elma Oyun`. Android paket adı: `com.elma4224.elmaoyun`. Dosya adı: `ElmaOyun`.
- Pencere: 1280x720, `stretch/mode="canvas_items"`, `stretch/aspect="expand"`. Renderer: `mobile`.
- Gönderim doğrudan `main` dalına, PR yok. Her commit mesajı şu satırlarla biter:
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` ve
  `Claude-Session: https://claude.ai/code/session_013Ua1SkoyKrJqQBbD3QLhpz`
- Repoya sır (parola, imza anahtarı) girmez. Android sürüm imzası bu planın dışında.

## Review Focus

1. **Kurulum betiği iki kez ya da repo yokken çalışırsa** oturum açılışı bozulmamalı: ikinci çalıştırma hiçbir şey indirmeden 0 ile çıkar (Görev 1, Adım 4).
2. **İndirme yarıda kesilirse** eski kurulum bozulmamalı: geçici klasöre indirip sonra taşır; hatalı sürümle sıfır olmayan kodla çıkar (Görev 1, Adım 5).
3. **Başarısız bir test** CI'ı durdurmalı: test çalıştırıcısı başarısızlıkta 1 ile çıkar (Görev 2, Adım 5).
4. **Xvfb zaten çalışıyorsa ya da DISPLAY ayarlıysa** MCP sarmalayıcısı ikinci bir Xvfb başlatmamalı (Görev 3, Adım 4).
5. **Android dışa aktarması sessizce boş dosya üretirse** CI başarısız olmalı: her çıktı `test -s` ile denetlenir (Görev 5, Adım 1).

---

### Task 1 (Görev 1): Godot kurulum betiği

**Dosyalar:**
- Oluştur: `tools/install-godot.sh`

**Arayüzler:**
- Üretir: `tools/install-godot.sh` — ortam değişkenleri `GODOT_VERSION` (varsayılan `4.8`), `GODOT_INSTALL_DIR` (varsayılan `/opt/godot`). Sonuç: `$GODOT_INSTALL_DIR/godot` çalıştırılabilir dosyası, `/usr/local/bin/godot` sembolik bağı (yazılabiliyorsa), şablonlar Global Constraints'teki klasörde. Kök değilse `sudo` kullanır. Xvfb ve `libgl1-mesa-dri` yoksa `apt-get install -y` ile kurar.

- [ ] **Adım 1: Mevcut kurulum olmadığını doğrula**

Çalıştır: `command -v godot; ls /opt/godot 2>&1`
Beklenen: `godot` bulunamaz, `/opt/godot` yok.

- [ ] **Adım 2: `tools/install-godot.sh` yaz**

`set -euo pipefail`. Kurulu sürüm `$GODOT_INSTALL_DIR/godot --version` ile `${GODOT_VERSION}.stable` öneki taşıyorsa ve şablon `version.txt` dosyası `${GODOT_VERSION}.stable` ise "Godot X zaten kurulu" yazıp 0 ile çıkar. Değilse `mktemp -d` içine indir (`curl -fsSL --retry 3`), editörü ve yalnızca listelenen şablonları Python `zipfile` ile çıkar (`unzip` kurulu olmayabilir), sonra hedefe taşı. Geçici klasör `trap` ile silinir.

- [ ] **Adım 3: Çalıştır ve sürümü doğrula**

Çalıştır: `bash tools/install-godot.sh && godot --version && cat ~/.local/share/godot/export_templates/4.8.stable/version.txt && ls ~/.local/share/godot/export_templates/4.8.stable | wc -l`
Beklenen: `4.8.stable.official.6b1d9928d`, `4.8.stable`, `10`.

- [ ] **Adım 4: İkinci çalıştırma hiçbir şey indirmemeli**

Çalıştır: `time bash tools/install-godot.sh`
Beklenen: "zaten kurulu" mesajı, çıkış 0, 5 saniyeden kısa.

- [ ] **Adım 5: Hatalı sürüm eski kurulumu bozmamalı**

Çalıştır: `GODOT_VERSION=0.0 bash tools/install-godot.sh; echo "exit=$?"; godot --version`
Beklenen: `exit=` sıfırdan farklı; `godot --version` hâlâ `4.8.stable.official.6b1d9928d`.

- [ ] **Adım 6: Commit ve gönder**

```bash
git add tools/install-godot.sh
git commit -m "Add Godot 4.8 install script"   # + iki imza satırı
git -c push.negotiate=true push origin main
```

---

### Task 2 (Görev 2): Başlangıç Godot projesi ve test çalıştırıcısı

**Dosyalar:**
- Oluştur: `project.godot`, `scenes/main.tscn`, `scripts/main.gd`, `tests/run_tests.gd`, `tests/test_main.gd`, `tests/fixtures/failing/test_always_fails.gd`, `tools/run-tests.sh`, `.gitignore`

**Arayüzler:**
- Tüketir: Görev 1'deki `godot` komutu.
- Üretir:
  - `res://scenes/main.tscn` kök düğümü `Main` (Control, tam ekran), içinde `Title` adlı Label, metni `"Elma Oyun"`, ortalanmış.
  - `tests/run_tests.gd` — `extends SceneTree`. `--` sonrasındaki `--dir=<res yolu>` argümanı ile klasör seçilir (varsayılan `res://tests`). Klasördeki `test_*.gd` dosyalarını yükler, her birinde `test_` ile başlayan metotları çağırır. Bir test `false` döndürürse ya da hata verirse başarısız sayılır. Her test için `PASS <dosya>::<metot>` / `FAIL ...` yazar, sonda `N passed, M failed`. Başarısızlık varsa `quit(1)`, yoksa `quit(0)`.
  - `tools/run-tests.sh` — önce `godot --headless --path . --import`, sonra `godot --headless --path . --script res://tests/run_tests.gd -- "$@"`; çıkış kodunu aynen döndürür.

- [ ] **Adım 1: Başarısız testi yaz**

`tests/test_main.gd`:
```gdscript
extends RefCounted

func test_main_scene_has_title() -> bool:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var title := scene.get_node_or_null("Title") as Label
	var ok := title != null and title.text == "Elma Oyun"
	scene.free()
	return ok
```
`tests/fixtures/failing/test_always_fails.gd`: tek metot `test_fails() -> bool: return false`.

- [ ] **Adım 2: `project.godot`, `tests/run_tests.gd`, `tools/run-tests.sh`, `.gitignore` yaz; çalıştır, başarısız olduğunu gör**

`project.godot`: `config/name="Elma Oyun"`, `run/main_scene="res://scenes/main.tscn"`, Global Constraints'teki pencere ve renderer ayarları. `.gitignore`: `.godot/`, `build/`, `.mcp/`.
Çalıştır: `bash tools/run-tests.sh; echo "exit=$?"`
Beklenen: `FAIL` (sahne yok), `exit=1`.

- [ ] **Adım 3: `scenes/main.tscn` ve `scripts/main.gd` yaz**

`main.gd` şimdilik yalnızca `extends Control`; sahne Label'ı içerir. Koyu arka plan (`ColorRect` ya da tema) serbest.

- [ ] **Adım 4: Testler geçmeli**

Çalıştır: `bash tools/run-tests.sh; echo "exit=$?"`
Beklenen: `1 passed, 0 failed`, `exit=0`.

- [ ] **Adım 5: Başarısız test 1 ile çıkmalı**

Çalıştır: `bash tools/run-tests.sh --dir=res://tests/fixtures/failing; echo "exit=$?"`
Beklenen: `0 passed, 1 failed`, `exit=1`.

- [ ] **Adım 6: Oyunu sanal ekranda aç, ekran görüntüsüne bak**

Çalıştır: `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --quit-after 30` ile hatasız açıldığını doğrula (MCP ile ekran görüntüsü Görev 3'te).
Beklenen: çıkış 0, `ERROR` satırı yok (ALSA ses uyarıları hariç).

- [ ] **Adım 7: Commit ve gönder** (`git add project.godot scenes scripts tests tools/run-tests.sh .gitignore`)

---

### Task 3 (Görev 3): Godot MCP (godot-mcp-runtime) kurulumu

**Dosyalar:**
- Oluştur: `.mcp.json`, `tools/godot-mcp.sh`, `tools/mcp_smoke.py`, `.claude/settings.json`

**Arayüzler:**
- Tüketir: `godot` (Görev 1), `res://scenes/main.tscn` (Görev 2).
- Üretir:
  - `.mcp.json` → sunucu adı `godot`, `"command": "bash", "args": ["tools/godot-mcp.sh"]`.
  - `tools/godot-mcp.sh` — `GODOT_PATH` yoksa `command -v godot` ya da `/opt/godot/godot`. `DISPLAY` boşsa ve `:99` üzerinde Xvfb yoksa `Xvfb :99 -screen 0 1280x720x24` arka planda başlatılır; `DISPLAY=:99`. `GODOT_MCP_DISABLE_ELICITATION=true`. Son satır: `exec npx -y godot-mcp-runtime@4.0.1`.
  - `tools/mcp_smoke.py` — sarmalayıcıyı stdio ile başlatır, `initialize`, ardından sırasıyla `run_project {projectPath: <repo kökü>}`, birkaç saniye bekleme, `take_screenshot {}`, `stop_project {}` çağırır. Hiçbir yanıt `isError` taşımamalı ve ekran görüntüsü yanıtında `"likelyBlank": false` olmalı; yoksa 1 ile çıkar.
  - `.claude/settings.json` → `{"enabledMcpjsonServers": ["godot"]}`.

- [ ] **Adım 1: Duman testini yaz ve sarmalayıcı yokken çalıştır**

Çalıştır: `python3 -I tools/mcp_smoke.py; echo "exit=$?"`
Beklenen: sarmalayıcı bulunamadığı için `exit=1`.

- [ ] **Adım 2: `tools/godot-mcp.sh`, `.mcp.json`, `.claude/settings.json` yaz**

- [ ] **Adım 3: Duman testi geçmeli**

Çalıştır: `python3 -I tools/mcp_smoke.py; echo "exit=$?"`
Beklenen: `exit=0`; ekran görüntüsü PNG yolu yazdırılır. PNG'yi aç ve "Elma Oyun" yazısını gör.

- [ ] **Adım 4: Xvfb zaten çalışırken ikinci kez çalıştır**

Çalıştır: `python3 -I tools/mcp_smoke.py; pgrep -c Xvfb`
Beklenen: `exit=0`, Xvfb süreç sayısı `1`.

- [ ] **Adım 5: Commit ve gönder** (`.mcp/` klasörü `.gitignore`'da olduğu için gönderilmez; `git status` ile doğrula)

---

### Task 4 (Görev 4): Dışa aktarma ayarları (Windows, Linux, Android)

**Dosyalar:**
- Oluştur: `export_presets.cfg`, `tools/export.sh`

**Arayüzler:**
- Tüketir: Görev 1 şablonları.
- Üretir:
  - Ön ayarlar: `"Windows Desktop"` → `build/windows/ElmaOyun.exe`; `"Linux"` → `build/linux/ElmaOyun.x86_64`; `"Android"` → `build/android/ElmaOyun.apk` (paket `com.elma4224.elmaoyun`, `gradle_build/use_gradle_build=false`, yalnızca `arm64-v8a`).
  - `tools/export.sh <preset> <debug|release>` — `--import` sonrası `godot --headless --path . --export-<mod> "<preset>" <yol>`; çıktı dosyası boşsa 1 ile çıkar.

- [ ] **Adım 1: Ön ayar yokken dışa aktarmanın başarısız olduğunu gör**

Çalıştır: `bash tools/export.sh "Windows Desktop" release; echo "exit=$?"`
Beklenen: `exit=1`.

- [ ] **Adım 2: `export_presets.cfg` yaz**

- [ ] **Adım 3: Windows ve Linux dışa aktar**

Çalıştır: `bash tools/export.sh "Windows Desktop" release && bash tools/export.sh Linux release && ls -la build/windows build/linux`
Beklenen: `ElmaOyun.exe` ve `ElmaOyun.x86_64`, her biri 50 MB'tan büyük.

- [ ] **Adım 4: Linux derlemesi açılmalı**

Çalıştır: `xvfb-run -a build/linux/ElmaOyun.x86_64 --quit-after 30; echo "exit=$?"`
Beklenen: `exit=0`.

- [ ] **Adım 5: Commit ve gönder.** Android bu konteynerde denenemez (Android SDK adresleri izinli değil); Görev 5'te CI'da doğrulanır.

---

### Task 5 (Görev 5): GitHub Actions ile otomatik derleme ve `son-surum` sayfası

**Dosyalar:**
- Oluştur: `.github/workflows/build.yml`

**Arayüzler:**
- Tüketir: `tools/install-godot.sh` (`GODOT_INSTALL_DIR=$HOME/godot`), `tools/run-tests.sh`, `tools/export.sh`.
- Üretir: `main`'e her gönderimde ve elle (`workflow_dispatch`) çalışan `build` iş akışı. Çıktılar: artifact olarak `ElmaOyun-windows`, `ElmaOyun-linux`, `ElmaOyun-android`; ayrıca `son-surum` etiketli ön sürüm (prerelease) sayfası `ElmaOyun-windows.zip`, `ElmaOyun-linux.zip`, `ElmaOyun.apk` dosyalarıyla her seferinde güncellenir (`gh release` + `GITHUB_TOKEN`, `permissions: contents: write`).

- [ ] **Adım 1: İş akışını yaz**

`ubuntu-24.04` üzerinde: checkout; `actions/cache` ile `~/godot` ve şablon klasörü (`godot-4.8` anahtarı); `install-godot.sh`; `run-tests.sh`; Java 17 (`actions/setup-java`, temurin); `keytool` ile hata ayıklama anahtarı üret, `GODOT_ANDROID_KEYSTORE_DEBUG_PATH/USER/PASSWORD` ayarla; editörü bir kez `--headless --editor --quit` ile açıp `~/.config/godot/editor_settings-4.8.tres` içine `export/android/android_sdk_path = "$ANDROID_HOME"` ve `export/android/java_sdk_path = "$JAVA_HOME"` yaz; üç dışa aktarma (Android `debug`); her çıktıyı `test -s` ile denetle; artifact yükle; `son-surum` sürümünü sil-yeniden-oluştur ya da `gh release upload --clobber`. Eylemlerin güncel ana sürümünü `git ls-remote --tags` ile doğrula.

- [ ] **Adım 2: Gönder ve çalışmayı izle**

Gönderim `workflow` izni yüzünden reddedilirse dur ve kullanıcıya dosyayı GitHub web arayüzünden eklemesini anlat.
Çalıştır: `curl -s "https://api.github.com/repos/elma4224/elma-oyun/actions/runs?per_page=1" | python3 -c '...status, conclusion...'` (tamamlanana kadar 1–2 dakikada bir).
Beklenen: `completed success`.

- [ ] **Adım 3: Sürüm sayfasını doğrula**

Çalıştır: `curl -s https://api.github.com/repos/elma4224/elma-oyun/releases/tags/son-surum | python3 -c '...assets name,size...'`
Beklenen: üç dosya; `ElmaOyun.apk` 20 MB'tan büyük.

---

### Task 6 (Görev 6): CLAUDE.md ve README

**Dosyalar:**
- Oluştur: `CLAUDE.md`. Değiştir: `README.md`

- [ ] **Adım 1: `CLAUDE.md` yaz** (Türkçe): proje düzeni; komutlar (`tools/install-godot.sh`, `tools/run-tests.sh`, `tools/export.sh`, `tools/mcp_smoke.py`); MCP kullanımı (`run_project` → `take_screenshot` → `stop_project`; değişiklikten sonra ekran görüntüsüyle kontrol); konteynerde renderer'ın OpenGL'e düştüğü notu; gönderim kuralı (doğrudan `main`, testler geçmeden gönderme); Godot 4.8 sabit sürüm.
- [ ] **Adım 2: `README.md` yaz** (Türkçe): oyunu indirme bağlantısı `https://github.com/elma4224/elma-oyun/releases/tag/son-surum`; Windows'ta çalıştırma (SmartScreen uyarısı: "Yine de çalıştır"); Android'de APK kurma (bilinmeyen kaynaklara izin); isteğe bağlı Godot 4.8 editörüyle açma.
- [ ] **Adım 3: Doğrula ve gönder.** README'deki bağlantı `curl -sI` ile 200 döndürmeli.

---

### Task 7 (Görev 7): Bulut ortamı (her oturumda Godot hazır)

**Arayüzler:**
- Tüketir: `tools/install-godot.sh`.
- Üretir: kişisel ortam `elma-oyun`, repo `elma4224/elma-oyun`, kurulum betiği:
  ```bash
  if [ -d elma-oyun ]; then bash elma-oyun/tools/install-godot.sh; fi
  ```

- [ ] **Adım 1: Betiği repo klasörünün üst dizininden (`/home/user`) çalıştır**

Beklenen: "zaten kurulu", çıkış 0. Ardından repo olmayan bir klasörden (`cd /tmp && bash -c '<betik>'`) çalıştır: çıkış 0, hiçbir şey yapmaz.

- [ ] **Adım 2: `create_environment`** — ad `elma-oyun`, `scope: personal`, `repositories: ["elma4224/elma-oyun"]`, `allowed_hosts: []`, `allow_package_managers: true`, `allow_mcp_servers: true`, `switch_session: network_only`. Kullanıcı onay penceresinde onaylar.

- [ ] **Adım 3: Doğrula** — `get_environment` yeni ortamı `has_setup_script: true` ile gösterir.

---

### Task 8 (Görev 8): Katalog eklentileri

- [ ] **Adım 1:** `SuggestPluginInstall` ile SpriteCook ve Mojulo 3D Studio kartını göster; kullanıcı claude.ai'de kurar.
- [ ] **Adım 2:** Kullanıcı kurduğunu söyleyince `ListPlugins` ile `enabled` olduklarını doğrula. Yeni bir oturumda yükleneceklerini kullanıcıya söyle.
