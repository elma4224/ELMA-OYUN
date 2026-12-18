# Oyun Geliştirme Altyapısı — Tasarım

Tarih: 2026-12-18
Durum: Onaylandı (sohbette)

## Amaç ve neden

Steam'de (Windows) ve mobilde yayınlanabilecek, ilgi çekici, 2D ya da 3D bir oyun
geliştirmek. Kodu Claude yazacak; kullanıcı Windows bilgisayarda oyunu indirip
oynayarak geri bildirim verecek. Bu aşama yalnızca **altyapı**: motor, MCP'ler,
eklentiler, otomatik derleme. Oyunun konusu sonraki aşamada seçilecek.

## Hedefler

- Her yeni bulut oturumu Godot hazır, oyunu çalıştırıp test edebilir halde açılsın.
- Claude oyunu çalıştırabilsin, hata çıktısını okuyabilsin, ekran görüntüsü
  alıp "görebilsin".
- Repoya her gönderimde Windows ve Android sürümleri otomatik derlensin,
  kullanıcı indirip oynayabilsin.
- Hiçbir kurulum geçici konteynerde kalmasın: her şey repoda ya da ortamın
  kurulum betiğinde.

## Hedef dışı (şimdilik)

- iOS sürümü (Mac + Xcode gerekir; ileride GitHub'ın macOS makineleriyle).
- Steam / Google Play hesapları ve mağaza sayfaları.
- Oyunun türü, konusu, sanat yönü.
- Reklam / satın alma (monetizasyon).

## Anti-hedefler

- Kullanıcının bilgisayarına kurulum zorunluluğu getirmek.
- Konteyner kapanınca kaybolan elle kurulum.

## Yaklaşımlar

| Yaklaşım | Artı | Eksi |
|---|---|---|
| **Godot, bulutta (seçilen)** | Ücretsiz, gelir payı yok; 2D+3D; ekransız çalışır; metin tabanlı sahne dosyaları yapay zekâ ile çalışmaya uygun; Windows/Android dışa aktarma | Mobil reklam eklentileri topluluk yapımı |
| Unity | Mobil reklam/gelir araçları olgun, pazar payı büyük | Editör kullanıcının bilgisayarında sürekli açık olmalı; Linux konteynerde çalışmaz; lisans |
| Godot, kullanıcının bilgisayarında | Gerçek ekran kartıyla çalışır | Bilgisayarın açık olması ve Remote Control kurulumu gerekir |

Seçim: **Godot 4.7.1 (kararlı), bulutta.** Kullanıcı kodu Claude'un yazmasını
ve Windows kullandığını söyledi; Unity editörünün sürekli açık olması bu düzene
uymuyor. Motor seçimi Claude'un kararı.

## Bileşenler

1. **Repo:** `elma4224/elma-oyun`, tek kaynak. Varsayılan dala doğrudan gönderim.
2. **Ortam kurulum betiği:** Godot 4.7.1 Linux ikili dosyası + dışa aktarma
   şablonları (GitHub sürümlerinden), Node.js tabanlı MCP'ler için bağımlılıklar.
3. **MCP'ler** (repodaki `.mcp.json`):
   - Godot projesini çalıştırma, hata okuma, sahne düzenleme için bir Godot MCP.
   - Çalışan oyundan ekran görüntüsü ve girdi taklidi için bir araç.
   - Hangi sunucuların seçileceği planda doğrulanır (aday: Coding-Solo/godot-mcp,
     godot-mcp-runtime).
4. **Katalog eklentileri:** SpriteCook (2D görseller), Mojulo 3D Studio (3D).
   Kurulumu kullanıcı claude.ai'deki kartla onaylar.
5. **Otomatik derleme:** GitHub Actions ile her gönderimde Windows `.exe` ve
   Android `.apk`; çıktılar indirilebilir.
6. **Başlangıç Godot projesi:** Boş ama çalışan bir proje (ana sahne, dışa
   aktarma ayarları), altyapının uçtan uca çalıştığını kanıtlamak için.
7. **CLAUDE.md:** Repoda nasıl çalışılacağı (Godot yolu, test komutları,
   derleme) gelecekteki oturumlar için.

## Kısıtlar

- Bulut konteyneri ekransız ve geçici; ağ erişimi izinli adres listesiyle sınırlı
  (github.com, npm, PyPI izinli; dl.google.com gibi Android SDK adresleri değil —
  Android derlemesi bu yüzden GitHub Actions'ta).
- `gh` CLI belirteci geçersiz; git gönderimi çalışıyor.

## Uygulayıcıya bırakılanlar

- Kesin MCP sunucu seçimi ve sürümleri.
- Ekransız ortamda ekran görüntüsü yöntemi (ör. Xvfb + yazılım renderer).
- GitHub Actions iş akışının ayrıntıları, Android hata ayıklama imzası.
