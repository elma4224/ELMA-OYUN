# ELMA-OYUN

Godot 4.8 ile yapılan **Jeot Kırıcı** oyunu. Küçük gemin Eklips, dağılmış bir gezegenin taş kuşağında vurulup bir uyduya düştü. Dronunu kayaların arasında uçurup taşları kendin toplarsın. Tezgâhta yarar, içindeki kumu süpürüp kristali çıkarır, temizlersin. İster sakla ister sat. Sonra mor tenli yabancılar hava kilidine yanaşır. (Repo ve indirme dosyalarının adı eski "Elma Oyun" adıyla kalıyor.)

## Oyunu indir

Son sürüm burada, her güncellemede otomatik yenilenir:

https://github.com/elma4224/ELMA-OYUN/releases/tag/son-surum

Sayfanın altındaki "Assets" bölümünden dosyayı indir:

- Windows: `ElmaOyun-windows.zip`
- Linux: `ElmaOyun-linux.zip`

Oyun yalnızca bilgisayar için yapılıyor. Listede `ElmaOyun.apk` duruyorsa o eski bir telefon sürümüdür, güncellenmez.

## Windows'ta çalıştırma

1. `ElmaOyun-windows.zip` dosyasını indir.
2. Sağ tıkla, "Tümünü ayıkla".
3. Çıkan klasördeki `ElmaOyun.exe` dosyasını çift tıkla.
4. "Windows bilgisayarınızı korudu" uyarısı çıkarsa: "Ek bilgi", sonra "Yine de çalıştır". Uygulama imzalı olmadığı için bu uyarı normaldir.

Oyun tam ekran açılır; `F11` pencereye alır. İlk açılış, ekran kartı hazırlanırken biraz uzun sürebilir. Bilgisayar zorlanırsa oyun grafiği kendisi hafifletir; elle seçmek için: Ayarlar, Grafik. Laptop ısınıyorsa Ayarlar'da "Kare sınırı"nı 30 yap. Klasördeki `LISANSLAR.txt` kullanılan serbest işlerin (Godot, yazı tipleri, piyano ve orkestra kayıtları, insan modeli) izin metinleridir.

## Tuşlar

| Tuş | Ne yapar |
|---|---|
| `W` `A` `S` `D` ya da oklar | yürü, `Shift` biraz hızlı |
| Fare | bak |
| `Boşluk` | zıpla; burada yerçekimi az, yükselip yavaş inersin |
| `E` | baktığın şeyi kullan |
| `V` | bakışı değiştir: karakterin arkasından ya da kendi gözünden |
| `Q` | tezgâhtan kalk; uçarken dronu eve çağır |
| `1`–`8` ya da fare tekerleği | tezgâhta alet değiştir |
| Sol tık | tezgâhta, kısa: kabuğu dinle |
| Sol tık (basılı tut, bırak) | vur; ne kadar tutarsan o kadar sert |
| `R` | mattaki taşı kenara koy (uygun alet yoksa) |
| `Tab` | tableti çıkar ya da kaldır |
| `J` | tablette günlük |
| `P` | tablette siparişler |
| `L` | tablette aletler, hangisi nasıl kullanılır |
| `U` | tablette uzaylılar |
| `K` | tablette kelimeler |
| `N` | tablette anılar |
| `T` | tablette taşlar |
| `H` | tablette bütün tuşlar |
| `F11` | tam ekran ya da pencere |
| `Esc` | duraklat |

Kabuk açılınca:

| Tuş | Ne yapar |
|---|---|
| Sol tık (basılı tut) | fırçayla kumu süpür, sonra kristali fırçala |
| `A` `D` | taşı çevir; temizlerken kristali yana çevir |
| `W` `S` | temizlerken kristali öne, arkaya çevir |
| `4` | kristal gevşeyince kıskaç |
| Sağ tık | kristali fareyle elinde çevir |
| `Boşluk` | su sık |
| `E` | kristali olduğu gibi bırak |

Uğuldayan taşa vurulmaz. Rezonans çatalını al (`8`), fareyle taşın üstünde gezdir, çubuk dolunca orada bekle. Üç ses tutunca taş açılır.

Dronu uçururken:

| Tuş | Ne yapar |
|---|---|
| Fare | dronun baktığı yer |
| `W` `A` `S` `D` | uç, `Shift` hızlan |
| `Boşluk` ve `C` | yüksel, alçal |
| Sağ tık ya da `F` | tara: taşlar birkaç saniye parlar |
| Sol tık (basılı tut) | kollar taşı alır |
| `M` | harita: hangi taş nerede; tıkladığın taşı pusula gösterir |
| `V` | dronun kendi gözü |
| `Q` | eve dön; bir daha basarsan hemen içeride |

O an hangi tuşun ne yaptığı ekranın sol altında yazar; Ayarlar'daki "Tuş yazıları" onu kapatır. Yeni oyunun başında bir de öğretici var. `Esc` ile Mola sayfasını açıp kapatabilir, istediğin zaman baştan açabilirsin.

Bu tuşların çoğu Ayarlar sayfasındaki "Tuşlar" bölümünden değiştirilebilir; oklar her zaman da çalışır.

## İsteğe bağlı: Godot editöründe aç

1. https://godotengine.org adresinden Godot 4.8'i indir.
2. Godot'u aç, "Import" de ve bu klasördeki `project.godot` dosyasını seç.

## Geliştirme

Kodu Claude yazıyor. `main` dalına her gönderimde testler çalışır, Windows ve Linux sürümleri derlenir ve yukarıdaki indirme sayfası güncellenir. Oyunun planı `docs/oyun-plani.md`, teknik ayrıntılar `CLAUDE.md` dosyasında.
