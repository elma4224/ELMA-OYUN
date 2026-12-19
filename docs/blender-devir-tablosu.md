# Blender devir tablosu (Adım 0)

Bu tablo, kodla üretilen her görselin hangi pakette Blender `.glb` ile değişeceğini gösterir. Kural ve sıra için `CLAUDE.md` içindeki "Görsel ve malzeme hattı" bölümüne bakın.

Durumlar:
- **Paket N:** o pakette `.glb` gelir. Testler geçince eski kod silinir.
- **Kalır:** oyun mantığı, fizik, ışık ya da çalışma zamanı efekti; Godot'da kalır.
- **Uyarlanır:** Godot'da kalır, ama veriyi koddan üretilen mesh yerine `.glb` mesh'inden okuyacak şekilde değişir.

## `mesh_kit.gd`

| Fonksiyon | Ne yapıyor | Devir |
|---|---|---|
| `chamfer_box` | pahlı kutu (tezgâh, kasa, panel, kapı parçaları) | son kullanıcısıyla emekli; en geç Paket 4 |
| `cylinder`, `add_bar`, `add_bolts`, `add_box` | silindir, çubuk, cıvata, kutu kurucuları | son kullanıcısıyla emekli (Paket 2–4) |
| `geode_half`, `geode_rim`, `_geode_rings`, `_geo_dir` | jeot kabuğu mesh'i ve ekvator halkası | **Paket 1** |
| `faceted_rock` | yüzlü kaya (uçan kırıntılar, cevher kutusu taşları) | kırıntılar **Paket 1** (küçük `.glb` kırıntı seti); kutu taşları **Paket 4** |
| `geode_outer_tris`, `geode_inner_tris`, `ray_tris`, `height_on` | vuruş noktası, tıklama ve oturma için üçgen verisi | **Uyarlanır** (Paket 1: üçgenler `.glb` mesh'inden okunur) |
| `_poly`, `_tint` | köşe renkli üçgen yardımcıları | **Kalır** (ıska izi ve tatlı nokta işareti gibi çalışma zamanı efektleri kullanıyor) |
| `add_mesh` | mesh ekler ve `material_override` koyar | **Kalır** yalnızca çalışma zamanı efektleri için; `.glb` üstünde kullanılmaz |
| `lowest_y`, `points`, `rest_on`, `basis_y` | yerleştirme ve oturtma | **Kalır** (her mesh ile çalışır) |

## `room_parts.gd`

| Fonksiyon | Ne yapıyor | Devir |
|---|---|---|
| `panel_wall` | modüler duvar panelleri, derzler, süpürgelik | **Paket 3** |
| `corner_post` | köşe dikmeleri | **Paket 3** |
| `porthole`, `ring`, `holed_plate` | lumboz çerçevesi ve camı | **Paket 3** (çerçeve `.glb`); ay ve yıldız görüntüsü uzay arka planı olarak **Kalır** |
| `starfield_texture` | lumboz içindeki yıldız dokusu | **Kalır** (uzay arka planı), Paket 3'te gözlem pencereleriyle birlikte yenilenir |
| `conduit`, `vent` | boru demeti ve havalandırma ızgarası | **Paket 3** |
| `airlock_door` | hava kilidi kapısı (çerçeve, conta, kanatlar, durum ışığı) | **Paket 3** (çift kanatlı hangar kapısı); durum LED'i emission maskesiyle |
| `_decal` | uyarı etiketleri | **Paket 3** (modül dokusuna bake) |
| `shelf`, `jar` | duvar rafı ve kavanozlar | **Paket 4** (numune rafları ve kavanozlar) |
| `desk_lamp` | mafsallı masa lambası modeli | **Paket 2** (model); `SpotLight3D` ve `LAMP_*` sabitleri **Kalır**, `.glb`'deki lamba başı düğümüne bağlanır |
| `crate`, `ore_bin` | malzeme kasaları, cevher kutusu | **Paket 4** |

## `station_mats.gd`

| Fonksiyon / sabit | Ne yapıyor | Devir |
|---|---|---|
| Palet sabitleri (`WHITE`, `ORANGE`, `FLOOR`...) | ortak renkler | Blender'a taşındı (`common.py` `PALETTE`); Godot kopyası HUD ve efektler için **Kalır** |
| `POLYMER_ROUGH`, `WALL_ROUGH`, `MAT_ROUGH`, `SHELL_ROUGH`, `MATTE_SPECULAR` | onaylı mat değerler | Blender'a taşındı (`common.py` `MATS`); Godot sabitleri son kullanıcıları ve testleri emekli olunca kalkar |
| `stone()` | jeot kabuğu ve kırıntı malzemesi | **Paket 1** |
| `polymer()`, `plastic()`, `metal()`, `mat_rubber()`, `solid()` | tezgâh, turuncu parçalar, metal, mat, düz renkler | **Paket 2** (tezgâh ve eşyaları); kalan kullanıcılar Paket 3–4 |
| `wall()`, `glass()` | duvar, zemin, tavan; lumboz camı | **Paket 3** |
| `emissive()` | LED, ampul, durum ışığı | `.glb` emission maskesi (Paket 2–3); yalnızca çalışma zamanı parıltıları **Kalır** |
| `hazard()`, `warning_decal()`, `stripe_texture()` | uyarı şeritleri ve etiketleri | **Paket 3** (modül dokularına bake) |
| `_cached` | malzeme önbelleği | son kullanıcısıyla emekli |

## `bench_props.gd`

| Fonksiyon | Ne yapıyor | Devir |
|---|---|---|
| `work_mat`, `_grid_texture` | çalışma matı ve ızgara dokusu | **Paket 2** |
| `hammer`, `chisel` | çekiç ve keski | **Paket 2** (vuruş animasyonu için tutma ve uç düğümleri aynı yerde olmalı) |
| `sorting_tray` | ayıklama tepsisi | **Paket 2** |
| `geode_half` | tezgâhta duran açık süs jeotları | **Paket 1** (kabuk ve kristaller hazır olunca) |
| `rock` | cevher kutusundaki taşlar | **Paket 4** |

## `workshop_room.gd`

| Fonksiyon | Ne yapıyor | Devir |
|---|---|---|
| `_build_shell` | duvarlar, zemin, tavan, derzler, süpürgelik, köşe dikmeleri, ön duvar ve kapı | **Paket 3** (yeni hangar; eski oda bu paket oturunca kalkar) |
| `_build_wall_props` | lumbozlar, borular, havalandırma, raf | **Paket 3** (raf **Paket 4**) |
| `_build_floor_props` | kasalar, cevher kutusu, yan kasa | **Paket 4** |
| `_build_desk_props` | tezgâh eşyalarının yerleşimi | yerleşim mantığı **Kalır**; modeller **Paket 2**'de değişir |
| `_build_environment` | ortam, ton eşleme, SSAO | **Kalır** |
| `_build_lights` | anahtar, dolgu, lumboz, kapı ışıkları | **Kalır** (Paket 3'te gömülü şerit ışık yuvaları gelince yeniden dağıtılır) |
| `_build_collisions`, `_prop_body`, `_box`, `_bounds` | çarpışma kutuları | **Kalır** (Paket 3'te hangar ölçülerine göre yeniden yazılır) |
| `_build_camera`, `bench_transform`, `_build_player`, `place`, `_read_args`, `_maybe_capture`, `build`, `_ready` | kamera, oyuncu, yerleşim, araçlar | **Kalır** |

## Tabloda olmayan ama görsel üreten diğer dosyalar

| Dosya / fonksiyon | Ne yapıyor | Devir |
|---|---|---|
| `workbench.gd`: `_build_top`, `_build_fascia`, `_build_cabinet`, `_build_tool_rack`, `_build_legs`, `_bolt` | tezgâh gövdesi | **Paket 2** |
| `minerals.gd`: `specimen`, `add_prism`, `_cluster`, `_chunk`, `_matrix`, `_dodecahedron`, `_nodule`, `_rock_surface` ve yardımcıları | 8 mineral taşı | **Paket 1** |
| `minerals.gd`: `crystal_material`, `rock_material`, `_pattern_material`, `_lapis_texture`, `_cloud_texture`, `_turquoise_texture`, `_malachite_bands`, `_noise_img` | mineral malzemeleri ve dokuları | **Paket 1** (bake) |
| `minerals.gd`: `ids`, `info`, `roll`, `rarity`, `rarity_tier`, `hint_color` | veri ve zar atma | **Kalır** |
| `geode_bench.gd`: `_new_geode` (kabuk mesh'i), `_decorate`, `_vein`, `_strip` (dikiş, damar ve benek desenleri) | kabuk görünüşü | **Paket 1** (desenler kabuk dokusuna bake edilir; tatlı noktalar `SEAM_SPOT`, `KNOT_SPOT` ve `VEIN_SPOT` ile hizalı kalır) |
| `geode_bench.gd`: `_place_marker`, `_crack_progress`, `_band`, `_branch`, `_scuff`, `_on_shell`, `_patch`, `_chips`, `_sparks`, `_apply_quality_look`, iç parıltı | çalışma zamanı efektleri | **Kalır** (`_apply_quality_look` `.glb` malzemesinin kopyası üzerinde çalışacak) |
| `workshop_hud.gd` | arayüz | **Kalır** |
