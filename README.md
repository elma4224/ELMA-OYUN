# ELMA-OYUN

Godot 4.8 ile yapılan oyun projesi. Oyunun türü ve hikayesi henüz belli değil; şu an ekranda yalnızca "Elma Oyun" yazan bir yer tutucu sahne var.

## Oyunu indir

Son sürüm burada, her güncellemede otomatik yenilenir:

https://github.com/elma4224/ELMA-OYUN/releases/tag/son-surum

Sayfanın altındaki "Assets" bölümünden dosyayı indir:

- Windows: `ElmaOyun-windows.zip`
- Android: `ElmaOyun.apk`
- Linux: `ElmaOyun-linux.zip`

Sayfada dosya yoksa derleme sürüyordur; birkaç dakika sonra yenile.

## Windows'ta çalıştırma

1. `ElmaOyun-windows.zip` dosyasını indir.
2. Sağ tıkla, "Tümünü ayıkla".
3. Çıkan klasördeki `ElmaOyun.exe` dosyasını çift tıkla.
4. "Windows bilgisayarınızı korudu" uyarısı çıkarsa: "Ek bilgi", sonra "Yine de çalıştır". Uygulama imzalı olmadığı için bu uyarı normaldir.

## Android'de kurma

1. Telefondan `ElmaOyun.apk` dosyasını indir ve aç.
2. İstenirse "bilinmeyen kaynaklardan yükleme" iznini ver.
3. "Yükle" de.

**Önemli:** Her yeni sürüm farklı bir geçici anahtarla imzalanır. Telefonda eski sürüm kuruluysa önce onu sil, sonra yenisini kur. Silince oyunun kayıtlı verisi gider.

## İsteğe bağlı: Godot editöründe aç

1. https://godotengine.org adresinden Godot 4.8'i indir.
2. Godot'u aç, "Import" de ve bu klasördeki `project.godot` dosyasını seç.

## Geliştirme

Kodu Claude yazıyor. `main` dalına her gönderimde testler çalışır, Windows/Linux/Android sürümleri derlenir ve yukarıdaki indirme sayfası güncellenir. Teknik ayrıntılar `CLAUDE.md` dosyasında.
