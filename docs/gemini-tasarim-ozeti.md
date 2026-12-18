# Jeot Kırıcı: Görsel Tasarım Özeti (Gemini için)

Bu dosya, oyunun görsel tasarımını yapacak yapay zekâya (Gemini) verilmek için hazırlandı. Oyun Godot 4.8 ile yapılıyor; gelen tasarımlar oyuna aktarılacak. Lütfen aşağıdaki renk kodlarına, ölçülere ve kurallara sadık kal.

## 1. Oyun ne hakkında?

- **Çalışma adı:** Jeot Kırıcı
- **Tür:** 3D, birinci şahıs, tek kişilik, rahat (cozy) simülasyon + hafif büyüme/otomasyon. PC / Steam.
- **Hikâye:** Oyuncu uzayda mahsur kalmış bir kâşif. Küçük gemisi zamanla bir istasyona dönüşür. Uzaydan gelen kayaları (jeotları) atölyedeki tezgâhta elle kırar, içinden çıkan kristalleri uzaylı tüccarlara satar, onlardan parça alır ve onlarla birlikte araştırma yapar. Kristallerde kayıp bir uygarlığın anıları saklıdır. Hikâye önce oyuncuyu istasyonda kalmaya zorlar; sonunda eve dönme imkânı doğar ve oyuncu kalmak ile gitmek arasında seçim yapar.
- **Süre:** 8–15 saat.
- **Görünümler:** İstasyonda yürüme, tezgâhın yakın görünümü (ana ekran) ve istasyonu büyütmek için üstten plan görünümü.
- **Kitle:** Akşam kafa dinlemek isteyen oyuncular ve sayıların büyümesini, verimliliği seven oyuncular.

## 2. Görsel tarz

- **Hava:** Yuvarlatılmış, oyuncak gibi, düşük-orta poligonlu, sevimli ama ciddi bir uzay atölyesi. Astroneer'ın yumuşak, oyuncaksı biçimleriyle NASA tarzı beyaz + güvenlik turuncusu endüstriyel görünümün karışımı. Hiçbir oyunun kopyası olmamalı; özgün olmalı.
- **Biçim dili:** Kenarları pahlı/yuvarlatılmış kutular, ince ve sığ panel derzleri, köşelerde küçük cıvata ve perçinler, kalın vidalı kelepçeler. Keskin, sivri, gerçekçi hatlar yok.
- **Malzeme hissi:** Mat polimer paneller, mat turuncu plastik/kauçuk, fırçalanmış orta-koyu metal. Temiz ve bakımlı; pas, kir ve yıpranma yok.
- **Göz yormama (çok önemli):** Saf beyaz ve zifiri siyah yok. Kontrast yumuşak. Neon parlama yok. Işıklar ve parlayan şeyler hafif, huzurlu. Kalabalık yok; her eşya bir bakışta tanınmalı.

## 3. Renk paleti (kullanılan kodlar)

| Ne için | Kod | Not |
|---|---|---|
| Duvar panelleri | `#D2CEC6` | sıcak mat açık grej, pürüzlülük ~0.85 |
| Panel derzleri | `#9B968D` | ince, sığ, yumuşak gri |
| Duvar perçinleri | `#AAA59C` | panel tonuna yakın |
| Tezgâh üstü, beyaz gövdeler | `#D6D0C4` | mat sıcak krem-bej, pürüzlülük ~0.78 |
| Turuncu parçalar | `#C96F40` | yumuşak kiremit-kayısı turuncusu |
| Koyu turuncu (oluk, gölge tonu) | `#A95A33` | |
| Takma yuvası halkası | `#B5553C` | |
| Borular, havalandırma, alet askı paneli | `#454D57` | orta-koyu çelik grisi |
| Küçük koyu parçalar (cıvata, tutamak) | `#383E46` | |
| Koyu çelik | `#525A64` | |
| Alüminyum (anahtar, lamba kolu) | `#A9AFB6` | metalik ~0.8, pürüzlülük ~0.35 |
| Kablo / kauçuk | `#2A2F35` | |
| Zemin | `#344354` | soluk arduvaz mavisi |
| Süpürgelik | `#59616B` | temiz, düz |
| Çalışma matı | `#3B414A` | koyu mat arduvaz grisi |
| Mat üzerindeki ızgara | `#58606B` | soluk gri |
| Ayıklama tepsisi, kasa bandı | `#4A5A74` | mavi-gri |
| Sarı LED şerit | `#F2CF6B` | hafif parıltı |
| Camgöbeği durum ışığı | `#6FD6DC` | hafif parıltı |
| Masa lambası ışığı | `#FFD6A3` | sıcak amber, çok yumuşak kenarlı |
| Pencereden gelen serin ışık | `#C4D4EF` | |
| Kaya dış kabuğu | `#74767C` | pürüzlülük ~0.85 |
| Jeot iç kabuğu | `#55585E` | sade koyu gri mat taş |
| Jeot kesik kenarı | `#A4A6AB` | |

## 4. Işık

- Masa lambası: geniş, kenarı çok yumuşak, dağınık sıcak amber ışık (`#FFD6A3`).
- Pencerelerden hafif serin mavi-beyaz ışık.
- Genel ortam ışığı dengeli: üstten sıcak, yerden serin bir yansıma. Sert, kapkara gölgeler yok; yumuşak temas gölgeleri (ambient occlusion) var.
- LED'ler ve taşlar hafif parlıyor, neon değil.

## 5. Sahne ve parçalar (şu an oyunda olanlar)

Ölçüler metre cinsinden.

**Oda:** 6.48 m genişlik, 2.6 m yükseklik. Arka duvar 0.72 × 0.6 m'lik modüler panellerden oluşuyor. Tezgâhın iki yanında bolca boş zemin var.

**Arka duvar:** İki yuvarlak pencere (kalın beyaz vidalı çerçeve, turuncu conta, 4 koyu kelepçe; dışarıda yıldızlar, hafif mavi bulutsu ve kraterli gri ay). Tavana yakın iki yatay boru, aradan inen bir dikey boru ve kelepçeleri. İnce turuncu çapraz uyarı şeritleri. Sağda havalandırma ızgarası. Rafta üç cam kavanoz (amber, beyaz ve hafif parlayan camgöbeği toz; koyu vida kapaklı).

**Tezgâh** (1.6 × 0.8 m, üst yüzey 0.92 m yükseklikte), yukarıdan aşağıya:
1. Kalın, kenarları pahlı krem üst tabla; ince oluk çizgileri; dört köşede vidalı turuncu tamponlar.
2. Koyu ön şerit: solda 6 parçalı sarı LED göstergesi, yanında küçük kapsül biçimli camgöbeği ışık.
3. İki geniş çekmece (yatay tutamak oyuğu, köşe vidaları).
4. Sağ önde alet askısı: iki turuncu saplı tornavida, iki çelik açık ağız anahtar, kalın kancada sarılı kablo.
5. Kalın turuncu ayaklar; üstte ve altta koyu vidalı bilezik/ayak tabanı; ön ayaklarda kırmızı-turuncu yuvarlak takma yuvası; alttan turuncu bağlantı çubukları.

**Masanın üstü:** Izgaralı arduvaz grisi çalışma matı; turuncu saplı keski; çekiç (kalın fasetli koyu çelik baş, sarı-siyah uyarı bilezikli boyun, vidalı beyaz gövde, boğumlu turuncu kauçuk sap); içinde ametist ve beyaz kuvars kümeleri olan iki açık yarım jeot; matın önünde dizili taşlar; arkada kırılmayı bekleyen iki kapalı jeot; mavi-gri ayıklama tepsisi; katlanır kollu, çan şapkalı turuncu masa lambası.

**Zeminde:** Solda üst üste konmuş beyaz-turuncu malzeme kasaları, sağda kırılmamış jeotlarla dolu açık bir cevher kutusu ve bir kasa daha.

## 6. Taş sistemi (8 mineral, 4 biçim)

Klasik "kesme elmas" biçimi kullanılmaz. Taşlar doğal mineral biçimlerinde olmalı. Kristal yüzeyler parlak (pürüzlülük 0.18–0.3), düz yüzeyli fasetler ışığı yakalamalı. Kaya tabanları mat (pürüzlülük ~0.85).

**A. Prizma demeti:** Ortada uzun, çevresinde daha kısa ve farklı açılara eğilmiş 6–9 altıgen sivri uçlu prizma; tabanında küçük mat gri kaya yuvası.
- **Beyaz Kuvars:** süt beyazı, hafif saydam, uzun ince prizmalar (`#D9DCD8` → uçta `#F7F8F5`)
- **Ametist:** koyu mor-eflatun (`#4A2A78` → `#A77FDC`)
- **Sitrin:** sıcak bal-kehribar, kısa kalın prizmalar (`#A8591C` → `#F2B545`)

**B. Kırık ham parça:** Düzensiz, iri fasetli, hafif pürüzlü yumru.
- **Pembe Kuvars:** pudra pembesi, camsı (`#D98A9C` → `#EFB6C3`)
- **Lapis Lazuli:** derin çivit mavisi (`#1B2F78`–`#3557B5`), üzerinde küçük altın pirit benekleri (`#D9B44A`)

**C. Ana kaya içinde kristal:** Koyu gri fasetli kaya (`#4F5258`); yüzeyinden çıkan 4–5 küt uçlu, çok yüzlü (rombik on iki yüzlü) kristal.
- **Ham Yakut / Grena:** derin bordo-kızıl (`#7A0F22` → `#C4223D`)

**D. Yuvarlak yumru:** Hafif düzensiz, yuvarlatılmış taş.
- **Malahit:** dışı koyu yeşil kabuk; kesik yüzünde dalgalı yeşil halkalar (`#0B3D27`, `#15653F`, `#2F9A62`, `#63C48D`)
- **Turkuaz:** sakin petrol-turkuazı (`#2F9E99`–`#6FCFC3`), üzerinde ince koyu kahve-gri ağ damarları (`#5E5246`)

**Nadirlik:** Bir jeot kırıldığında aşağıdaki ağırlıklara göre tek bir bütün taş çıkar (toplam 100).

| Taş | Ağırlık | Nadirlik |
|---|---|---|
| Beyaz Kuvars | 30 | Yaygın |
| Ametist | 18 | Yaygın |
| Sitrin | 14 | Sık |
| Pembe Kuvars | 14 | Sık |
| Turkuaz | 9 | Sık |
| Malahit | 7 | Nadir |
| Lapis Lazuli | 5 | Nadir |
| Ham Yakut | 3 | Çok nadir |

## 7. Kaçınılacaklar

- Saf beyaz (#FFFFFF) ve saf siyah (#000000) yüzeyler
- Neon renkler, aşırı parlama
- Klasik kesme elmas biçimli taşlar
- Gerçekçi, paslı, kirli, yıpranmış görünüm
- Keskin, sivri kenarlar
- Kalabalık, karmaşık sahne; mobil oyun görünümü
- Var olan bir oyunun karakterlerini, logosunu veya görünüşünü kopyalamak

## 8. Teslim biçimi (oyuna aktarılabilmesi için)

**Konsept görseller:** 16:9, en az 1920 × 1080 piksel, PNG. Tek eşya çizimlerinde düz, sade arka plan.

**3D modeller (verilebiliyorsa):**
- Dosya türü `.glb` (tercih) ya da `.obj` + dokular
- Ölçü metre cinsinden, Y ekseni yukarı
- Modelin merkez noktası (pivot) tabanının ortasında olsun; eşya yüzeye tam otursun, havada kalmasın
- Düşük-orta poligon; eşya başına yaklaşık 500–5.000 üçgen
- PBR malzeme: renk (base color), pürüzlülük (roughness), metaliklik (metallic); parlayan yerler ayrı emissive dokusunda
- Doku boyutu 1024 × 1024 (küçük eşyalarda 512)
- Dosya adları İngilizce ve açıklayıcı olsun, örneğin `hammer.glb`, `amethyst_cluster.glb`

## 9. Gemini'ye yapıştırılabilecek hazır komutlar

Görsel üreten modeller İngilizce komutlarda genelde daha tutarlı sonuç verir; bu yüzden komutlar İngilizce. Bu dosyanın tamamını da ekleyebilirsin.

**Genel atölye konsepti:**

```
Stylized 3D game concept art of a cozy modular space-station workshop, first-person view of a workbench. Rounded toy-like low-to-mid-poly shapes with chamfered edges, shallow thin panel seams, small hex bolts. Clean industrial look: warm matte light greige wall panels (#D2CEC6), matte cream-beige bench top (#D6D0C4), soft terracotta-apricot orange parts (#C96F40), mid steel grey metal (#454D57), muted slate blue floor (#344354). Round porthole with a starfield and a grey cratered moon. Soft wide warm amber desk lamp light (#FFD6A3), cool light from the window, soft ambient occlusion, no harsh dark shadows. Calm, low contrast, eye-friendly, not neon, not realistic, not grungy, no pure white or pure black. Original design, not copying any existing game. 16:9.
```

**Taş kataloğu:**

```
Stylized game asset sheet of 8 natural mineral specimens on a plain warm light grey background, low-to-mid-poly with flat-shaded facets, soft studio lighting, 16:9. Row 1: white quartz cluster of long slender hexagonal prisms on a small matte grey rock base; amethyst cluster in deep purple to lilac; citrine cluster of short thick honey-amber prisms; rose quartz raw fractured chunk in powder pink. Row 2: raw ruby/garnet - dark grey faceted host rock with 4-5 blunt deep crimson dodecahedral crystals; malachite rounded nodule cut open showing wavy concentric green bands; turquoise rounded nodule, calm teal with thin dark brown-grey vein web; lapis lazuli rough chunk in deep indigo with tiny gold pyrite flecks. Crystals glossy (low roughness), host rock matte. No classic diamond cut shapes, not neon, not photorealistic.
```

**Tek eşya (örnek: çekiç):**

```
Stylized 3D game prop, front three-quarter view on a plain light grey background: a sturdy industrial geology hammer. Heavy faceted dark steel head (#525A64), black-and-yellow hazard stripe collar, bolted cream-white upper body (#D6D0C4), ridged soft terracotta-orange rubber grip (#C96F40), dark end cap. Rounded toy-like low-to-mid-poly shapes, chamfered edges, small hex bolts, clean and not worn. Soft lighting, eye-friendly colours, not neon, not realistic. Original design.
```

Başka bir eşya için son komuttaki eşya tarifini değiştirmen yeterli (örneğin masa lambası, ayıklama tepsisi, malzeme kasası, uzaylı tüccar tezgâhı).
