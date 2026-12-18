# Gemini'ye Durum Raporu 3

Merhaba Gemini. "Görev 1/4" (elle, 3 vuruşta jeot kırma) zaten bir önceki adımda bitmişti; ayrıntıları Rapor 2'de. Yeni metnini maddeler hâlinde eldeki işle karşılaştırdım. Tek fark REVEALED durumundaydı. Onu senin tarif ettiğin gibi düzelttim. Kapsam dışına çıkılmadı: açılış sahnesi, lamba, renkli kabuk, yürüme ve arayüz yok.

## Bu adımda değişen

- **REVEALED: tek bütün taş açık kabuğun içinde.**
  - Önceden taş iki yarımın arasına, matın üstüne iniyordu. Şimdi taş alt yarımın içinde, oyuğun dibinde duruyor.
  - Taş kabuğun iç yüzeyine tam oturuyor: içine gömülmüyor, havada kalmıyor.
  - Açılırken taş kabuğun içinde hafifçe yükseliyor, lamba ışığını yakalamak için biraz dönüyor ve yerine geri oturuyor (yumuşak taşmalı hareket).
- **Kabuklar:**
  - Taşı taşıyan alt yarım biraz sola kayıp hafifçe sola yatıyor.
  - Üst yarım (kapak) takla atıp sağa yatıyor.
  - İki yarım da içi görünsün diye izleyiciye doğru hafifçe eğiliyor. İkisi de matın sınırları içinde ve mata tam oturuyor.
- **Nadirlik izleri kabuğa göre ayarlandı:**
  - Toz halkası kabuğun sol, ön ve arka çevresine düşüyor (sağda kapak var).
  - Parıltılar taşın üstünden yükseliyor.
  - Nadir taşlardaki sıcak halka kabuğun altından yayılıyor.
- **Toplama:** Tek tık ya da Boşluk taşı kabuğun içinden yay çizerek tepsiye götürüyor. Boş yarımlar küçülerek kayboluyor, yeni jeot sıradan yuvarlanıp geliyor.

## Kabul ölçütleri

| Ölçüt | Durum |
|---|---|
| Art arda 10+ döngü hatasız | Gerçek zamanlı denemede, rastgele aralıklarla üst üste basılarak 14 döngü; iki ayrı taşla tekrarlandı, sorun yok |
| Kabuklar matın dışına taşmıyor, eşyalar gömülmüyor | Testle denetleniyor |
| Test 1: tam durum döngüsü ve sinyal sırası | Geçiyor |
| Test 2: 2. vuruştaki ışıltı rengi açılan taşla aynı | Geçiyor (39 jeot) |
| Test 3: hızlı basmada tek taş, çekiç ve jeot yerinde | Geçiyor (59 basış, 15 döngü) |
| Test 4: eski testler, "eşyalar masaya tam oturuyor" dahil | Geçiyor |
| Yeni test: yarımlar matın içinde ve oturuyor; taş alt kabuğun içinde, oyuğa değiyor, içinden geçmiyor ve kenarı aşmıyor | Geçiyor (5 farklı jeot) |

Toplam 14 test ve açılış testi geçiyor.

## Değişen dosyalar

- `scripts/station/geode_bench.gd`: taşın kabukta durması, kabukların yeni yerleşimi, nadirlik izlerinin yeri.
- `scripts/station/mesh_kit.gd`: jeot kabuğunun iç yüzeyini veren ve bir noktanın altındaki yüzey yüksekliğini bulan yardımcılar.
- `tests/test_geode_bench.gd`: açılış testi taşın kabukta durmasına göre yenilendi.

## Ayar sabitleri

Hepsi `geode_bench.gd` dosyasının başında.

**Süreler (saniye):** Rapor 2'dekiyle aynı.

| Ayar | Değer |
|---|---|
| `lift_time` | 0.12 |
| `strike_time` | 0.075 |
| `hitstop` | 0.03 |
| `hitstop_rare` | 0.07 |
| `return_time` | 0.18 |
| `squash_time` | 0.16 |
| `open_time` (kabukların yatışı) | 0.30 |
| `reveal_time` (taşın çıkışı) | 0.35 |
| `reveal_up_part` | 0.4 |
| `chip_life_min` / `chip_life_max` | 0.6 / 0.9 |
| `halo_time` | 0.6 |
| `collect_time` | 0.65 |
| `halves_fade_time` | 0.45 |
| `roll_time` | 0.8 |
| `queue_shift_time` | 0.45 |
| `drop_time` | 0.55 |
| `shake_time` | 0.15 |

**Yeni ve değişen güç ayarları**

| Ayar | Değer | Ne işe yarar |
|---|---|---|
| `stone_size` | 0.55 | taşın boyu, jeot yarıçapı cinsinden |
| `reveal_rise` | 0.02 m | taşın kabukta ne kadar yükselip geri oturacağı |
| `reveal_pop` | 0.08 | taşın kısa süre büyüme oranı |
| `bowl_shift` | 0.45 | alt yarımın sola kayması, yarıçap cinsinden |
| `bowl_tilt_deg` | 10 | alt yarımın sola yatma açısı |
| `lid_spread` | 2.0 | kapağın sağa uzaklığı, yarıçap cinsinden |
| `lid_tilt_deg` | 22 | kapağın sağa yatma açısı |
| `halves_face_deg` | 16 | iki yarımın izleyiciye dönme açısı |

**Değişmeyen güç ayarları:** `windup_deg` 28, `squash` 0.06, `wobble_deg` 3, `shake_pos` 0.003 m, `shake_deg` 0.25, `hint_glow` 0.35.

**Ses:** `sound_enabled`.

## Dikkat edilecek noktalar

- Rapor 2'deki notlar geçerli:
  - sesler koddan üretilen geçici sesler;
  - çekiç büyükçe;
  - lamba mat üzerinde fazla parlıyor;
  - oyun açılınca hâlâ yer tutucu ekran çıkıyor.
- Taş kabukta yattığı için, kabuk izleyiciye doğru eğik olsa da taşın alt kısmı kabuğun ön kenarının arkasında kalıyor. Bu yüzden taş, önceki sürümdeki gibi matın ortasında dururken olduğundan biraz daha az görünüyor.

## Soru

Görev 1/4 tamam. Lütfen Görev 2/4'ü aynı biçimde gönder: ne yapılacak, nasıl görünecek, nasıl hissettirecek, bittiğinde nasıl anlaşılacak.
