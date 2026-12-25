# CLAUDE.md

Bu dosya bu repoda çalışan her Claude Code oturumu için talimattır. Sahibi Türkçe konuşur, teknik biri değil, Windows kullanır; sohbette Türkçe ve sade yaz. Kod, yorum ve komutlar İngilizce kalır.

## Proje

- Godot 4.8 oyunu **Jeot Kırıcı** (repo: `elma4224/ELMA-OYUN`). Tek kişilik, yalnızca PC (Windows; Linux da derlenir). Yürürken oyuncunun omzunun arkasından, tezgâhta kendi gözünden oynanır; V her an değiştirir. Ana sahne `scenes/game.tscn` (`GameRoot`): kapak menüsü canlı atölyenin üstünde durur. Atölye tek başına `scenes/workshop_room.tscn` ile de açılır (testler, resimler).
- **Oyunun planı `docs/oyun-plani.md`.** Sahibin 31 soruya verdiği cevaplardan çıkarıldı; orada "Karar" yazan her şey onun kararıdır, sormadan değiştirme. Ürün özeti `PRODUCT.md`. Eski Gemini belgeleri (`docs/gemini-*`) yalnızca geçmiştir: Gemini akışı bitti, kararları Claude verir.
- Sahip işlerin sormadan, adım adım yapılmasını istedi. Büyük adımlarda resim ve kısa özet gönder.
- Godot sürümü sabit: `4.8-stable` (`godot --version` -> `4.8.stable.official.6b1d9928d`). Değiştirme.
- Oyun/pencere adı `Jeot Kırıcı`. Repo adı, paket adı `com.elma4224.elmaoyun` ve çıktı dosya adı `ElmaOyun` eski adla kalır.
- Geminin adı **Eklips** (sahibin kararı; önce Ceviz'di). Amblemi `K.eclipse` (`tools/blender/kit.py`), tabelası `SignShip`, afişi `PosterShip`. Kayıt dosyaları `ceviz_*.json` adıyla kalır, eski kayıtlar açılsın diye.
- Pencere 1280x720, `stretch/mode=canvas_items`, `aspect=expand`; renderer `forward_plus`. Dışa aktarılan oyun tam ekran açılır (`mode.template`), projeden çalışan pencerede; oyuncunun seçimi `user://ekran.cfg`'ye yazılır ve motor onu ilk kareden önce okur.

## Görünüş kuralları (sahibin birinci önceliği)

- Basit, boş ya da yapay zekâ işi gibi durmayacak. Tok, yuvarlak hatlı, oyuncak gibi; her aletin tek ve gerçek bir işi var, her eşyanın bir sebebi var.
- Krem, lacivert, kiremit turuncusu; saf beyaz, saf siyah, neon yok. Uzaylılar düz mor, zarif, robotumsu değil.
- Var olan oyun, film, müzik ya da karakter kopyalanmaz. Gerçek dünyadan bayrak ve simge kullanılmaz.
- Menüler ve ekrandaki kartlar yumuşak karttır (sahibin kararı; kâğıt, yırtık kenar, damga ve eski doku istemiyor): kemik beyazından bir ton açık, temiz bir yüz, dört köşesi yuvarlak, içeri doğru eriyen turuncu kenar, altında yumuşak gölge, lacivert büyük yazı. Hepsi `UiKit` ve `SoftBox`tan gelir: sayfa `sheet_box`, ekrandaki kart `slip_box`, sayfadaki kart `card_box`, durum `badge`, doluluk `gauge`, köşesi yuvarlak resim `photo`, çizilen yuvarlak parça `patch`. El yazısı yalnızca tabletteki günlükte ve anılarda. Başlık üstünde küçük etiket, renk geçişli yazı, buzlu cam, tek kenarı kalın kutu, emoji ya da simge harf yok. Kontrast en az 4,5:1; her düğmenin üstüne gelme, odak, basılı ve kapalı hâli var.
- Oyundaki bütün yazılar (sahibin kuralı): kısa, sade, günlük Türkçe; oyuncuya "sen" denir, günlükte oyuncu kendi ağzından yazar. Abartılı söz (eşsiz, büyüleyici, muhteşem, kadim, gizemli, sonsuz boşluk), "X değil, Y" ve "sadece X değil, aynı zamanda Y" kalıbı, üçlü sıralama, özlü söz gibi biten cümle, "Tebrikler!", "Hazır mısın?" gibi hazır laf, emoji, uzun tire ve bol ünlem yok. Açıklamaların hepsi aynı kalıpla başlamasın. Yabancıların cümleleri de böyle: kısa ve günlük, atasözü gibi değil (`tests/test_texts.gd` bir kısmına bakar). Yeni yazı eklerken ya da eskileri gözden geçirirken `.claude/skills/yazi-duzelt` becerisini kullan; `python3 tools/yazilar.py` bütün yazıları satırıyla döker.

## Görsel hat: Blender -> `.glb` -> Godot (kalıcı kural)

Her 3D varlık ve yüzey malzemesi betikle Blender'da (4.x `bpy`) yapılır, dokusu bake edilir, `.glb` içine gömülür.

**Yasak:** GDScript'te ilkel şekillerle eşya, mobilya ya da oda yapmak; kodla düz `StandardMaterial3D` yazmak; `.glb` dokusunu `material_override` ile ezmek. Kodda kalanlar yalnızca çalışma zamanı efektleridir (çatlak, iz, kırıntı, toz/buz örtüsü, ışın, kask camı, canlı ekran, gökyüzü shader'ları), ışıklar, çarpışmalar ve oyun mantığı.

- Gerçek metre, glTF `Y-up`, temiz ASCII adlar, pivot taban-orta (jeotlarda ekvator merkezi). Mimari `0.72` m ızgaraya oturur.
- Keskin kutu yok: pah + `Weighted Normal`. Albedo 0.03–0.96 arası, AO albedoya çarpılı.
- Godot glTF'deki specular'ı okumaz: `common.py` değeri `jk_specular` diye yazar, `GlbModels` uygular.
- Bake tuzakları: Blender 4.0'ın `ROUGHNESS` geçişi yanlış değer verir (roughness ve metallic Emission üzerinden bake edilir, değiştirme); üst üste binen eş düzlemli yüzler siyah çıkar; delikli düz yüzler ve ince uzun üçgenler kötü bake edilir; aşağı bakan alçak yüzlere az doku ayrılır (adı `Overhead` olan parçalar hariç). Ubuntu Blender'ında gürültü giderici yok, kapalı kalmalı.
- Basılı yüzeyler (etiket, not, afiş, ekran) gerçek söz ve gerçek veri taşır: karalama, gri çubuk, yer tutucu yok. Taş ve kabuk resmi katalogdakinin aynısıdır (`K.stone`, `K.picture`), el yazısı `K.hand` / `K.note`, bir takımın etiketleri `like=` ile aynı boydadır. Baskı düz boyadan üç kat, not ve kavanoz etiketi gibi küçükler altı kata kadar sık dokunur (`kit.py`: `PRINT`, `SMALL`, `_layout`); çizim de o sıklığa yetecek büyüklükte olmalı. Doğrudan yüzeye boyanan yazı ve yuvarlak rozet altına gölge düşürmez (`_sheer`; bake onları `paint` ile ayrı işler, yoksa çevrelerinde koyu bir çerçeve kalır), kâğıt ve etiket düşürür. Resmi derisi olan parçanın adı `Painted` olur (Zuva küresi, testi). Fiyat, bölge, kabuk ya da oda adı değişirse ilgili model yeniden basılır (`tests/test_prints.gd` bakar).

| Ne | Betik | Çıktı |
|---|---|---|
| Jeot kabukları; yirmi mineral, her birinin bir de kırık ikizi (`<ad>_broken`) | `tools/blender/build_geodes.py`; `build_minerals.py` (ilk sekizi), `build_gems.py` (öbür on ikisi) | `assets/models/{geodes,minerals,chips}` |
| Tezgâh, çekiç, keski, lamba, tepsi | `build_workbench.py` | `assets/models/{bench,props}` |
| İşe özel aletler; kemerin halkası, kılıfı, kancası (`--gear`) | `build_tools.py` | `assets/models/tools` |
| Döner tabla, kum fırçaları, temizleme aletleri, sehpası | `build_fine.py` | `assets/models/tools/fine_tools.glb` |
| Taşın içindeki kum | `tools/rock/build_sand.py` | `assets/rock` |
| Hangar modülleri | `build_hangar.py` | `assets/models/hangar` |
| Oyuncunun tableti | `build_tablet.py` | `assets/models/hangar_props/tablet.glb` |
| İlk filmdeki cıvata ile anahtarı | `build_wrench.py` | `assets/models/tools/wrench.glb` |
| Hangar eşyaları, makineler, odalar; konukların rafı, hediyeleri, sandığı | `build_hangar_props.py`, `build_machines.py`, `build_rooms.py`, `build_gifts.py` (`kit.py` ile) | `assets/models/hangar_props` |
| Uzaylılar | `tools/people/sculpt.py` -> `build_people.py` | `assets/models/people` |
| Oyuncunun karakteri | `tools/people/get-human.sh`, `player.py --game`, `faces.py --game` -> `tools/blender/bake_player.py` | `assets/models/people/suit.glb`, `head_*.glb` |
| Karakterin yürüyüşü (gerçek hareket kayıtlarından ölçülür) | `tools/people/get-motions.sh`, `gait.py` | `scripts/station/gait.gd` (kaynaklar `assets/models/people/KAYNAKLAR.md`) |
| Karakterin resimleri | `tools/ui/render_looks.py` | `assets/ui/pics/look_*` |
| Oyuncunun eli | `tools/people/hands.py` -> `build_people.py --only hand` (ters bake olan yerleri `mend.py` onarır); tutuşlar `hand_poses.py` | `assets/models/people/hand.glb` |
| Dron, parçaları; kaidesi, el aletleri | `build_drone.py`, `build_stand.py` | `assets/models/drone` |
| Geminin dıştan görünüşü | `build_hull.py` | `assets/models/ship` |
| Ayaklar, merdiven, odaların direkleri, geminin çevresindeki eşyalar | `build_outpost.py` | `assets/models/ship/outpost.glb` |
| Gökyüzü, Zuva; kuşaktaki kayalar | `tools/space/build_space.py`, `build_belt.py` | `assets/space` |
| Açılış filminin dumanı ve tozu | `tools/space/build_puffs.py` | `assets/space/puffs.png` |
| Geminin durduğu uydu: yer, tepeler, yerdeki taşlar | `tools/space/build_moon.py` | `assets/space/moon*`, `scripts/station/moon_rocks.gd` |
| Menülerin küçük simgeleri (`sign_*`) | `tools/ui/build_ui_art.py` | `assets/ui` |
| Oyunun simgesi, açılış resmi | `tools/ui/render_pictures.py --only icon_geode` -> `build_icon.py` | `assets/ui/icon.*`, `splash.png` |
| Katalog resimleri, tamir kitabının resimleri (`fix_*`), dronun parça şeması | `tools/ui/render_pictures.py` -> `print_pictures.py` | `assets/ui/pics` |
| Anı kartları, son resimleri | `tools/ui/memories.py` -> `print_memories.py` | `assets/ui/memories` |
| Yabancıların portreleri | `tools/ui/render_visitors.py` | `assets/ui/pics/who_*` |
| Müzik, sesler | `tools/music/get-samples.sh`, `pieces.py`, `sfx.py` | `assets/audio` (kaynaklar `KAYNAKLAR.md`) |

Her betiğin başında tam komutu yazar. Blender betikleri: `bash tools/blender/blender.sh <betik> -- <argümanlar>`; çoğunda `--only`, `--draft <klasör>` (bake'siz taslak resim) var. Heykel ve baskı betikleri numpy, scipy, scikit-image, pillow ister (`/opt/pyenv/bin/python`).

Yeni `.glb` ya da doku gelince: `godot --headless --path . --import`, `bash tools/blender/fix-imports.sh`, sonra yine `--import`. Betik doku sıkıştırmasını ayarlar (albedo/roughness/emission BC7, normal BC5) ve hangi modellerin uzakta sadeleşeceğini (`generate_lods`: eşya, tezgâh, alet, gemi, dron, insan; öbürleri kendi biçimini korur). Blok izi çıkan doku `tools/blender/lossless-textures.txt`'ye yazılır. Yeni `class_name` eklenince de önce bir kez `--import` gerekir. Bake'ten sonra `/opt/pyenv/bin/python -I tools/blender/check_uv.py`: iki yüzey aynı doku parçasını paylaşıyorsa (harfin üstünde leke, lambada delik) hangi parçalar olduğunu yazar. Yazılı bir şey eklenince ya da yeri değişince, bake'ten önce `bash tools/blender/blender.sh tools/blender/check_prints.py` (~15 sn): üstü örtülen, kenardan taşan, havada duran ya da zemini altındaki boyadan ayrı duran baskıları yazar.

## Kod haritası

- `scripts/game/` oyunun kuralları ve verisi. `GameState` tek bir oyunun her şeyini ve değiştiren her kuralı tutar (sahne bilmez, testleri hızlıdır). Veri tabloları: `ToolData`, `ResearchData`, `RoomData`, `CharacterData`, `StoryData`, `MemoryData`, `VisitData`, `Economy`; dil `ZuvaTongue`; siparişler `OrderBook`; konukların bıraktığı liste `GuestList` ve hediyeleri `GiftData` (yetişmezse ceza yok); kayıt `SaveStore` (yuva başına bir JSON, `user://`); ayarlar `GameSettings` (grafik üç düzey; `FrameWatch` yavaş bilgisayarı fark eder, oyun kendisi hafifletir; saniyedeki kare `pace` ile ekranın hızının eşit bir payıdır); tuşlar `KeyMap` (oyuncu Ayarlar'da değiştirir: kodda `KEY_E` değil `is_action_pressed("interact")`, ekrana yazarken `KeyMap.name_of` ya da `[E]` + `KeyMap.fill`; tuş resimleri `KeyHelp.caps("{w}{a}")`); uzaylıların dışarıda geçen kısa filmleri `FilmData`; müzik `MusicBox`; hepsini birleştiren `GameRoot`.
- `scripts/station/` atölye ve odalar. `WorkshopRoom` hepsini kurar: `Hangar` (duvarlar), `HangarProps`, `RoomLight`, `GeodeBench` (taş işçiliği: yar, süpür, temizle; aşağıda), `BenchTools` (alet rayı ve eldeki alet), `TabletHold` (tableti ele almak ve bırakmak; sayfası `scripts/ui/tablet_screen.gd`), `StoneHold` (masadaki ve raftaki taşı ele alıp bakmak), `GuestCorner` (hava kilidinin yanında: liste, sandık, hediye rafı), `WorkshopPlayer` (yürüme, tezgâh, iki bakış), `PlayerBody` (oyuncunun karakteri: adım, bakış, kask, el hareketi), `BeltTools` (kemerde asılı aletler), `WristScreen` (bilek ekranı, sırttaki ad), `PlayerHands` + `PlayerHand` (kendi gözünden görünen eller), `DressingStage` (kapakta ve seçim sayfasında duran karakter), `DroneStation` (dronu uçurmak: iniş, uçuş, tarayıcı, kollar, dönüş; `DroneModel` dronun kendisi, `DroneStand` kaidesi, `DroneScreen` bilgisayarı, `BeltField` kayalar ve taşlar, `ShipHull` geminin dışı, `MoonGround` üstünde durduğu yer; göstergeler `scripts/ui/drone_hud.gd`), `DroneWork` (kaidenin başında elle tamir ve parça takma; işlerin adımları `RepairData`, yandaki resimli kitap `scripts/ui/drone_book.gd`), `VisitStage` + `Visitor` + `Airlock` (ziyaretler), `GuestFilm` (ziyaretten önceki kısa film), `StationRooms` + `StationRoom` + `RoomSets` + `RoomDoor` (odalar), `SpaceView`, `RoomSound`.
- `scripts/ui/` sayfalar. Her sayfa `UiScreen`'den türer, `make_sheet()` ile kartını açar ve `UiKit` parçalarını kullanır.
- `tests/` testler; `tests/run_tests.gd` çalıştırıcı; `tests/fixtures/failing/` çalıştırıcının hatayı yakaladığını deneyen kasıtlı kötü test.

Taş işçiliği (`GeodeBench`, halleri `IDLE, CRACKING, OPENING, DIGGING, CLEANING, REVEALED, COLLECTING`):
- Uğuldayan taşa çatalla basılmaz: çatal elde taşın üstünde gezdirilir, doğru yerde `BenchTools.NOTE_TIME` kadar durunca ses tutulur, üçüncüsünde taş kendiliğinden açılır.
- Temizlerken `A`/`D` kristali yana, `W`/`S` öne arkaya çevirir; kirin yirmide biri kalınca (`GemDirt.DONE`) temiz sayılır. Kazarken ele önce en geniş fırça gelir (`FineWork.first_digger`).
- `SplitWork` (`gb.split`) yarma: dinleme (`tap`), çekicin kalkması, vuruşun yargısı (`judge`: yer ve güç; `BANDS`, `RUN`), çatlağın yürümesi. `FineWork` (`gb.fine`) süpürme, kıskaç, temizleme; burada kristal hiç zarar görmez (sahibin isteği), sağlamlık yalnızca yarmada düşer. `SandFill` taşın içindeki kum (yükseklik alanı: `sweep` süpürür, `blow` üfler, `settle` kaydırır; `KINDS` renkler, `TOOLS` aletler), `GemDirt` kristalin üstündeki kir, `Crumbs` tane ve toz, `scripts/ui/hand_marks.gd` güç yayı ve çekme göstergesi.
- Yirmi mineralin adı, nadirliği ve huyu (`hard`, `grip`, `dirt`, `brittle`) `Minerals.DATA`'da, fiyatı `Economy.PRICE`'ta, hangi kabuktan çıktığı `GeodeBench.SHELLS`'te. Model her yerde `Minerals.model_of(id, kalite)` ile alınır: kırık kristal her yerde kırık görünür. Yeni bir mineral eklenince: betik, resim (`min_<ad>`, `min_<ad>_broken`), bu üç tablo, afiş ve kiosk.
- Kristalin sağlığı `integrity` (0–100), kalitesi `GeodeBench.quality_for`. Kenara konan ya da yarıda kalan taş sağlığını ve içindeki kristali saklar (`info["whole"]`, `info["mineral"]`).
- `tools/balance/bench_hand.gd` bu işi fareyle yapan el: robot da testler de onu kullanır. Yeni bir hareket ya da alet eklenirse ona da eklenir.

İlerlemenin hızı: uğuldayan taşların arası oyun ilerledikçe açılır (`GameState.MEMORY_GAPS`); kendi başına uçan dronlar cevher kutusunun son iki yerini oyuncuya bırakır (`OWN_PLACES`), yoksa oyuncu uçup uğuldayan taş bulamaz. Fiyatlar, araştırma ve taş sırası değişince `tests/test_balance.gd` bakar.

Dikkat edilecekler:
- `gb.instant = true` testlerde animasyonları atlar.
- Oyunda tek insan vardır, o da oyuncu: başka insan adı, mürettebat, vardiya yazılmaz (test bakar). Görünüş `CharacterData`'dan gelir (dört baş, altı tulum rengi) ve oyunu değiştirmez.
- `PlayerBody` hazır animasyon kullanmaz: botlar yere basar ve orada kalır, gövde yaylarla izler. Yürüyüş değişince `tests/test_third_person.gd` ayağın kaymadığına bakar.
- Dron uçarken karakteri `PilotPlace` yönetir (`player.led`): koltuğa yürür, oturur (`PlayerBody.sit_with`), kolları tutar, camdan drona bakar; dron dönünce oyuncunun yerine geri yürür. Kumanda masası ya da koltuk değişirse oradaki ölçüler de değişmeli.
- Bir alet iki yerde birden görünmez: oturunca tezgâhta ya da elde, kalkınca kemerde (`BenchTools.carried`, `BeltTools.HANGS`); usta çekici ödünç alınca (`lend`) ikisinde de yok.
- Kaideler `StationRooms.stands` ve `room.stand_of(i)` ile bulunur: ilk dron holde, öteki ikisi dron hangarında.
- Eller aletleri `BenchTools.GRIPS`'teki tutma noktasından kavrar; alet modeli değişirse o satır da değişir. Pozlar `PlayerHand.POSES`, elle yazılmaz: `hand_poses.py` çözer.
- İki elin birbirine girip girmediğini `tools/balance/hand_gap.gd` ölçer (parmak ve kol kapsülleri; `deep` artıysa eller o kadar metre iç içe, eksiyse o kadar ayrı). El pozu, fırça yeri (`FineWork.BRUSH_*`, `PALM_HEEL`) ya da kaide işi (`DroneWork.PALM_AT`, `OVER_LEFT`) değişince `test_hands` ve `test_repair` buna bakar.
- Öğretici `Tutor` (`scripts/ui/tutor.gd`): baştaki adımlar `STEPS`'te, sonradan bir kez anlatılan aletler `LATER`'da (öğrenilince `ders_<ad>` bayrağı), araya girenler `BETWEEN`'de; ne zaman bittikleri `_done()` ve `_learn()`'da. Her kart basılacak tuşu resmiyle yazar, tuş denenince yanına tik konur. Oyunda yeni bir temel iş ya da alet olursa oraya bir kart eklenir. `GameState.tutor` kayda giden adımdır (-1 bitti, eski kayıtlarda hep -1); mola sayfası ve tablet onu baştan başlatır, `tutor_from` o andaki sayıları tutar. İlk uçuşun dersi ayrıdır: `DroneHud.GUIDE` ile `DroneStation._teach()` aynı sırada kalmalı. Hikâye oyuncuyu ilk kez bir yere yolluyorsa yeri `StoryData.PLACES`'e yazılır, üstünde iğne çıkar.
- Sol alttaki tuş kartı `KeySlip` (`scripts/ui/key_slip.gd`) o an ne yapılabiliyorsa onu yazar; yeni bir alet `KeySlip.TOOL`'a, yeni bir yürüme tuşu `FOOT`'a, uçuş tuşu `FLIGHT`'a satır ister (test bakar). Ayarlar'daki "Tuş yazıları" onu kapatır.
- Tablet (`TabletScreen`): sayfalar `PAGES`'te, her birinin kendi tuşu var (`KeyMap.SHORT`); `Tab` son bakılanı açar. Sayfa modelin camının üstüne çizilir (`TabletHold` tableti gözün önüne o ölçüde tutar), bu yüzden `build_tablet.py`'deki cam ya da `TabletScreen.PAGE` değişirse öteki de değişir (test bakar). Aletin nasıl kullanıldığı `ToolData`'daki `how` satırındadır. Saat ve gün yazısı `UiKit.clock_text` / `day_text`.
- Konukların filmleri `FilmData.FILMS`: her sahne kameranın yolu, süresi ve kimin ne yaptığıdır; oynatan `GuestFilm`. Hikâyedeki ziyaretlerin her birinin bir filmi olur (test bakar). Film dışarıda, kapının önünde geçer; kameralar kapıya yakınsa `z` en az 10,1 olmalı, yoksa gövdenin içine girer. Bittiğinde her şeyi `_end()` geri koyar.
- Kuşakta havada taş durmaz: `BeltField` taşları geminin çevresine, yere dağıtır (13 m'den 72 m'ye); geminin dibine, bir eşyanın üstüne ya da dronun sığmadığı yere koymaz (`_lay_stone`). Kendi başına dönen dron geminin üstünden (`DroneStation._over_the_ship`), yoluna çıkan kayanın, direğin ya da sandığın da üstünden aşar (`_over_what_stands_there`); dışarı konan yeni bir eşya `MoonGround.boxes()`'a girer, dron onu oradan bilir.
- Siparişler ve konuklar: ilk uzaylıdan sonra ilk sipariş hemen gelir (`GameState.ORDER_SOON`, `FIRST_ORDER`), hikâyedeki iki konuk arasında `GUEST_REST` kadar oyun saniyesi geçer (`guest_left` kayda gider).
- Shader'da eksi olabilecek bir sayının kuvveti alınmaz (`pow(max(x, 0.0), p)`): ekran kartında NaN çıkar ve beyaz lekeler parıldar. İnce desenler `hash` ile hücre hücre değil, uzaklıkla sönen çizgiyle yapılır; yoksa uzaktan titrer (`tests/test_shaders.gd` bakar).
- Uçuş haritası `FlightMap`: taranmamış taşın yerini `BeltField.place()` kaydırarak verir, gerçek yeri göstermez. İşaretli taş `DroneStation.mark`, iğne çizimi `UiKit.draw_pin`.
- Yeni bir tuş eklenince `KeyMap.LATER`'a yazılır: oyuncu o tuşu eskiden başka işe verdiyse onunki kalır, yeni iş boş bir tuş alır.
- Yabancıların cümlelerinde yalnızca `ZuvaTongue.WORDS`'teki sözcükler geçer, her sözcük hep aynı anlama gelir (test bakar). Yeni sohbet `VisitData.TALK`'a, bir oda ya da alete bağlı söz `REMARKS`'a eklenir.
- Oyun sırasında gelip giden her şey (alet, konuk, dron, taş örtüsü) yüklenirken bir kez kurulur, sonra yalnızca gösterilip gizlenir. Kendi malzemesi olan bir düğümü silip yeniden yapmak, malzemenin bir anahtarını (`use_z_clip_scale`, saydamlık, gölge) oyun içinde çevirmek ya da `surface_get_arrays` ile geri okumak ekran kartına programlarını baştan yazdırır; tezgâhtan kalkınca oyunun kapanmasının en güçlü şüphelisi buydu (konteynerde yinelenemedi). Shader ve sahneler `load` ile değil `Kept.shader` / `Kept.scene` ile alınır. Gerçek çizimde `Performance.PIPELINE_COMPILATIONS_*` sayaçları ikinci seferde artmamalı.
- Dışarısı: gemi uydunun üstünde durur (`MoonGround.FLOOR`, hol döşemesinin 5,6 m altı). Pencereden ve uçarken aynı model görünür, `set_flight` yalnızca malzemeleri değiştirir. Dron yeri modelden değil `moon_shape.png`'den duyar (`MoonGround.height`). `outpost.glb` ya da `build_moon.py` içindeki `PROPS` değişince `build_moon.py --only mesh,skin` yeniden çalışır: eşyaların gölgesi yerin dokusundadır. Dron `ShipHull.HATCH`'ten çıkar, `ShipHull.GATE`'ten girer; yerleri `build_hull.py` ile aynı olmalı (test bakar).
- Dışarıdaki güneş yalnızca `BeltField.LAYER`'dakilerin gölgesini çizer; dışarı konan her şey o katmanda olmalı, yoksa ışık da almaz. Uzaktan geminin içindeki eşyalar çizilmez (`OutsideView.INSIDE_SEEN`).
- Karenin en pahalı işi gölgelerdir. İçerideki güneşin haritasına yalnızca ışınların değdiği eşyalar girer: `RoomLight.spare_the_sun(props)` ötekileri kurulurken `SHADE_LAYER`'a taşır. İçeriyi aydınlatan yeni bir ışığın ya da kameranın maskesi bu katmanı da içerir (`tests/test_sunlight.gd` bakar). Ana lamba yalnızca Yüksek ayarda iki haritalıdır.
- Kare hızı sınırlıdır (Ayarlar'da "Kare sınırı", başta 60). `GameSettings.pace` onu ekranın hızına bölünen en yakın sayıya çeker, Mola sayfasında ve pencere arkadayken 30'a iner. Sınırsız oyun 165 Hz ekranda aynı resmi iki üç kat fazla çizip laptopu ısıtıyordu.
- `.gdshaderinc` içindeki bir işlev `struct` döndüremez (Vulkan'da derlenmez), `out` parametre kullanılır; içindeki yerel adlar, onu alan shader'ın `uniform` adlarıyla çakışmamalı. Başsız testler bunu görmez, gerçek çizimde bakılır.
- Dışarısını `room.outside` (`OutsideView`) açıp kapatır: gövde, güneş, hava, lambalar, içerinin gizlenmesi. Onu dron da açılış filmi de kullanır; dışarıda görünmesi gereken düğüm `show_outside(true, [...])` listesine girer, yoksa uzaktan bakınca gizlenir.
- Açılış filmi `OpeningFilm`: sahneler `SCENES`'te, yazılar `StoryData.FILM`'de. Her şeyi oyunun kendi odasında oynatır, `_end()` hepsini geri koyar. Filme yeni bir şey (ışık, gizlenen eşya, taşınan gövde) eklenince geri koyması da oraya yazılır; `tests/test_opening_film.gd` her anda geçilince odanın aynı kaldığına bakar. Duman, toz ve kıvılcım `FilmBits`, yazı ve göz kapakları `FilmFrame`.
- `vertex()` içinde `POSITION` yazılırken `VERTEX` de değişiyorsa, `fragment()` görüş yerini kendi `varying`'inden okumalı: Godot `VERTEX`'i bir kez daha çevirir.
- `depth_draw_never` yazan bir malzeme opak olsa da saydamlarla birlikte, uzaklığa göre sıralanır. Gökyüzü (`space_sky`) bu yüzden `RENDER_PRIORITY_MIN` ile en önce çizilir; yoksa duman, alev ve kıvılcım boş gökyüzünün önünde bazen kaybolur. Ortam ışığı gökyüzünden alınıyorsa onu `background_energy_multiplier` kısar, `ambient_light_energy` bir şey yapmaz.
- Taş kalitesi (`quality`) yazıdır, sayı değil. `get_meta(ad, null)` hata basar, önce `has_meta`.

## Komutlar

Hepsi repo kökünden.

- `bash tools/install-godot.sh` Godot 4.8 ve export şablonları (tekrar çalıştırmak güvenli). Godot yoksa ilk iş bu.
- `bash tools/install-blender.sh` Blender 4.0 (bulut konteyneri her seferinde sıfırdan gelir).
- `bash tools/run-tests.sh` bütün testler, dört süreçte paralel (~15 sn) + ana sahneyi 120 kare çalıştıran açılış testi + robot oyuncunun ilk dört dakikası. Betik hatası da başarısızlık sayılır. `--dir=res://tests/fixtures/failing` ile başka klasör.
- `bash tools/export.sh "<Windows Desktop|Linux>" <debug|release>` -> `build/`. Yanına `LISANSLAR.txt` de yazar (`tools/licenses.gd`); yeni bir yazı tipi ya da kayıt eklenirse oraya ve `SettingsScreen.CREDITS`'e de eklenir.
- `godot --headless --path . -s res://tools/balance/report.gd -- 1` oyunu kurallarla baştan sona oynayan deneme oyuncusu: ne ne zaman açılıyor, oyun kaç saat sürüyor (sonuna `4` eklenirse dört oyunun özeti). Fiyat, süre ya da hikâye sırası değişince çalıştır; `tests/test_balance.gd` sınırları korur.
- `godot --headless --fixed-fps 30 --path . -s res://tools/balance/robot.gd -- 700 new 1` robot oyuncu: gerçek oyunu yalnızca tuş ve fareyle oynar, takıldığı her yeri ve her betik hatasını `FAIL` diye yazar (baştan sona ~2 dakika; son satır hata sayısı). `new` yerine `late` (bütün alet ve odalar), `visits` (bütün ziyaretler ve son), `monkey` (rastgele basar) ya da bir kayıt dosyası verilebilir; `ROBOT_SAVES=<klasör>` on dakikada bir kayıt bırakır. Tezgâha, sayfalara, odalara ya da ziyaretlere dokunan her değişiklikten sonra çalıştır.
- `tools/balance/repair_hand.gd` tamir işlerini fareyle yapan el: robot da testler de onu kullanır; `RepairData`'ya yeni bir hareket eklenirse ona da eklenir.
- `tools/gaps.gd` duvar, tavan ve zemin birleşimlerinde uzayın göründüğü yerleri arar (komutu başında yazar). Yeni bir duvar ya da oda modülünden sonra çalıştır; kubbenin camı doğal olarak sayılır. Çatlakların arkasını `Hangar.seal` kapatır.
- `python3 -I tools/mcp_smoke.py` MCP duman testi. `tools/ci-run-annotated.sh <komut>` CI'da hatanın son 40 satırını nota yazar.

Test yazma: dosya `tests/test_*.gd`, `extends RefCounted`; metot `test_*() -> bool`, yalnızca tam `true` geçer; `await` kullanılabilir; 60 saniyede bitmeyen test düşer; `tests/` taraması alt klasörlere inmez.

## Resimle kontrol

Görüntüyü etkileyen her değişiklikten sonra oyundan resim al ve gerçekten bak. Konteynerde ekran kartı yok; Forward+ yazılım Vulkan'ıyla (lavapipe) çalışır, bir atölye karesi 20–60 saniye sürer. O yüzden arka planda çiz:

```
Xvfb :99 -screen 0 1920x1080x24 &
DISPLAY=:99 VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 960x540 -s <resim çeken betik> -- <çıktı>
```

`.mcp.json` içindeki `godot` sunucusu da kullanılabilir (`run_project`, `take_screenshot`, `stop_project`). Ses sürücüsünün dummy'ye düşmesi konteynerde beklenir.

## CI ve yayın

- `main`'e her push `.github/workflows/build.yml` çalıştırır: testler, Windows ve Linux dışa aktarma, Linux oyununun açılış testi, `son-surum` ön sürümünün `ElmaOyun-windows.zip` ve `ElmaOyun-linux.zip` ile yerinde güncellenmesi. Android derlemesi kaldırıldı (karar: yalnızca PC); `export_presets.cfg`'deki Android ayarı durur.
- Repo ayarlarındaki "immutable releases" KAPALI kalmalı.
- İndirme sayfası: https://github.com/elma4224/ELMA-OYUN/releases/tag/son-surum
- Konteynerdeki `gh` belirteci geçersiz. Push'tan sonra kimliksiz `curl` ile bak (saatte en fazla 60 istek):
  1. `curl -s "https://api.github.com/repos/elma4224/ELMA-OYUN/actions/runs?per_page=1"` -> `head_sha`, `status`, `conclusion`
  2. `.../actions/runs/<run_id>/jobs` -> hangi adım
  3. `.../check-runs/<job_id>/annotations` -> hata metni
  4. `.../git/refs/tags/son-surum` -> etiket senin commit'inde mi

## Kurallar

- Doğrudan `main`'e gönder; Pull Request açma. `git -c push.negotiate=true push origin main` (sığ klonda negotiate olmadan HTTP 413 gelebilir).
- Testler geçmeden gönderme.
- Commit mesajı oturumun verdiği ek satırlarla biter.
- `.godot/`, `build/`, `.mcp/` git'e girmez.
- Repoya sır koyma. İmza bilgileri yalnızca GitHub Secrets / ortam değişkeni olabilir. Sahibin kişisel bilgilerini dış servislere gönderme.
- Sahip Gemini API anahtarı vermek istemedi; bir daha sorma.
