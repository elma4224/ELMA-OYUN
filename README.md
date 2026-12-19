# ELMA-OYUN

Godot 4.8 ile yapılan **Jeot Kırıcı** oyunu: uzay istasyonundaki atölyede, tezgâhta jeot kırıp içinden taş çıkarıyorsun. Oyun açılınca doğrudan atölyede yürürsün; tezgâha `E` ile oturur, `Q` ile kalkarsın. (Repo ve indirme dosyalarının adı eski "Elma Oyun" adıyla kalıyor.)

## Oyunu indir

Son sürüm burada, her güncellemede otomatik yenilenir:

https://github.com/elma4224/ELMA-OYUN/releases/tag/son-surum

Sayfanın altındaki "Assets" bölümünden dosyayı indir:

- Windows: `ElmaOyun-windows.zip`
- Android: `ElmaOyun.apk`
- Linux: `ElmaOyun-linux.zip`

Sayfa her güncellemede yerinde yenilenir; derleme sürerken eski dosyalar indirilebilir kalır.

## Windows'ta çalıştırma

1. `ElmaOyun-windows.zip` dosyasını indir.
2. Sağ tıkla, "Tümünü ayıkla".
3. Çıkan klasördeki `ElmaOyun.exe` dosyasını çift tıkla.
4. "Windows bilgisayarınızı korudu" uyarısı çıkarsa: "Ek bilgi", sonra "Yine de çalıştır". Uygulama imzalı olmadığı için bu uyarı normaldir.

## Android'de kurma

1. Telefondan `ElmaOyun.apk` dosyasını indir ve aç.
2. İstenirse "bilinmeyen kaynaklardan yükleme" iznini ver.
3. "Yükle" de.

Yeni sürüm eskisinin üzerine kurulur ("Güncelle"), kayıtlı veri kalır.

**Ara sıra gerekebilir:** Telefon "Uygulama yüklenmedi" derse eski sürümü bir kez sil, sonra yenisini kur (silince oyunun kayıtlı verisi gider). Bu yalnızca 7 günden uzun süre güncelleme olmadığında olur, çünkü o zaman imza anahtarı yenilenir.

## İsteğe bağlı: Godot editöründe aç

1. https://godotengine.org adresinden Godot 4.8'i indir.
2. Godot'u aç, "Import" de ve bu klasördeki `project.godot` dosyasını seç.

## Geliştirme

Kodu Claude yazıyor. `main` dalına her gönderimde testler çalışır, Windows/Linux/Android sürümleri derlenir ve yukarıdaki indirme sayfası güncellenir. Teknik ayrıntılar `CLAUDE.md` dosyasında.
