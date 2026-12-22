# Blender devir tablosu (tamamlandı, geçmiş kaydı)

Devir bitti: aşağıda "Paket 4" yazan parçalar da `build_hangar_props.py` ile geldi, eski kodları silindi. Bu tablo yalnızca neyin nereden geldiğini gösteren bir kayıttır; güncel hat `CLAUDE.md` içindedir.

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
| `geode_half`, `geode_rim`, `_geode_rings`, `_geo_dir` | jeot kabuğu mesh'i ve ekvator halkası | **Paket 1 — bitti, silindi** (`assets/models/geodes/*.glb`, `tools/blender/build_geodes.py`) |
| `faceted_rock` | yüzlü kaya (cevher kutusu taşları, ay, süs kaya) | kırıntılar **Paket 1 — bitti** (`assets/models/chips/rock_chips.glb`); ay **Paket 3 — bitti** (`assets/models/hangar/moon.glb`); kalan kullanıcı cevher kutusu taşları **Paket 4** |
| `geode_outer_tris`, `geode_inner_tris`, `ray_tris`, `height_on` | vuruş noktası, tıklama ve oturma için üçgen verisi | **Uyarlandı** (Paket 1): `geode_outer_tris`/`geode_inner_tris` silindi, üçgenler `GeodeModels.shell_geometry` ile `.glb` mesh'inden okunur; `ray_tris`, `height_on` kalır |
| `_poly`, `_tint` | köşe renkli üçgen yardımcıları | **Kalır** (ıska izi ve tatlı nokta işareti gibi çalışma zamanı efektleri kullanıyor) |
| `add_mesh` | mesh ekler ve `material_override` koyar | **Kalır** yalnızca çalışma zamanı efektleri için; `.glb` üstünde kullanılmaz |
| `lowest_y`, `points`, `rest_on`, `basis_y` | yerleştirme ve oturtma | **Kalır** (her mesh ile çalışır) |

## `room_parts.gd`

| Fonksiyon | Ne yapıyor | Devir |
|---|---|---|
| `panel_wall` | modüler duvar panelleri, derzler, süpürgelik | **Paket 3 — bitti, silindi**: `assets/models/hangar/hangar_walls.glb` (`WallPanel`, `WallPanelInset`, `WallUpper`) |
| `corner_post` | köşe dikmeleri | **Paket 3 — bitti, silindi**: `hangar_walls.glb` `CornerPost` |
| `porthole`, `ring`, `holed_plate` | lumboz çerçevesi ve camı | **Paket 3 — bitti, silindi**: `hangar_openings.glb` `PortholeWall`, cam `hangar_glass.glb`; dışarısı `space_backdrop.glb` + `moon.glb` |
| `starfield_texture` | lumboz içindeki yıldız dokusu | **Paket 3 — bitti, silindi**: yıldızlar ve bulutsu Blender'da `space_backdrop.glb` emission dokusuna bake |
| `conduit`, `vent` | boru demeti ve havalandırma ızgarası | **Paket 3 — bitti, silindi**: `hangar_metal.glb` `PipeRun`, `hangar_floor.glb` `FloorVent` |
| `airlock_door` | hava kilidi kapısı (çerçeve, conta, kanatlar, durum ışığı) | **Paket 3 — bitti, silindi**: `assets/models/hangar/airlock_door.glb` (çift kanat, konsol, durum ışığı emission maskesinde) |
| `_decal` | uyarı etiketleri | **Paket 3 — bitti, silindi** (zemin çizgileri `floor_lines.glb`) |
| `shelf`, `jar` | duvar rafı ve kavanozlar | **Paket 3'te sahneden kalktı, silindi**; numune rafları **Paket 4**'te `.glb` olarak gelir |
| `desk_lamp` | mafsallı masa lambası modeli | **Paket 2 — bitti**: kod modeli silindi, `assets/models/bench/desk_lamp.glb` (`LampBody`, `LampHead`) yüklenir; `SpotLight3D` ve `LAMP_*` **Kalır**, ışık `Head` düğümünde abajurun içinde (`LAMP_LIGHT_Y`) |
| `crate`, `ore_bin` | malzeme kasaları, cevher kutusu | **Paket 4** |

## `station_mats.gd`

| Fonksiyon / sabit | Ne yapıyor | Devir |
|---|---|---|
| Palet sabitleri (`WHITE`, `ORANGE`, `FLOOR`...) | ortak renkler | Blender'a taşındı (`common.py` `PALETTE`); Godot kopyası HUD ve efektler için **Kalır** |
| `POLYMER_ROUGH`, `WALL_ROUGH`, `MAT_ROUGH`, `SHELL_ROUGH`, `MATTE_SPECULAR` | onaylı mat değerler | Blender'a taşındı (`common.py` `MATS`); Godot sabitleri son kullanıcıları ve testleri emekli olunca kalkar |
| `stone()` | yüzlü kaya malzemesi | jeot kabuğu ve kırıntılar **Paket 1 — bitti** (artık kullanmıyor); kalan kullanıcılar (ay, kutu taşları, süs kaya) **Paket 3–4** |
| `polymer()`, `plastic()`, `metal()`, `mat_rubber()`, `solid()` | tezgâh, turuncu parçalar, metal, mat, düz renkler | tezgâh ve eşyaları **Paket 2 — bitti** (artık kullanmıyor); kalan kullanıcılar Paket 3–4 |
| `wall()`, `glass()`, `mat_rubber()`, `WALL_ROUGH`, `MAT_ROUGH` | duvar, zemin, tavan; lumboz camı; eski mat | **Paket 3 — bitti, silindi** |
| `emissive()` | LED, ampul, durum ışığı | **Paket 3 — bitti, silindi** (tavan şeritleri, kapı ışığı ve nişler `.glb` emission maskesinde) |
| `hazard()`, `warning_decal()`, `stripe_texture()` | uyarı şeritleri ve etiketleri | **Paket 3 — bitti, silindi** |
| `_cached` | malzeme önbelleği | son kullanıcısıyla emekli |

## `bench_props.gd`

| Fonksiyon | Ne yapıyor | Devir |
|---|---|---|
| `work_mat`, `_grid_texture` | çalışma matı ve ızgara dokusu | **Paket 2 — bitti**: `_grid_texture` silindi, `assets/models/bench/work_mat.glb` (oluklar ve çerçeve bake) |
| `hammer`, `chisel` | çekiç ve keski | **Paket 2 — bitti**: `hammer.glb`, `chisel.glb`; orijinler eski aletlerle aynı (`HAMMER_FACE/GRIP`, `CHISEL_TIP/BUTT` değişmedi) |
| `sorting_tray` | ayıklama tepsisi | **Paket 2 — bitti**: ayrı `assets/models/props/sorting_tray.glb` (4 bölme, satın alınabilir eşya olarak tezgâhtan bağımsız düğüm) |
| — | çatlak hileleri posteri | **Paket 2 — yeni**: `assets/models/props/crack_guide_poster.glb`, tezgâhın sol kenarına kıskaçlı eğik pano, `Workbench` düğümünün çocuğu |
| `geode_half` | tezgâhta duran açık süs jeotları | **Paket 1 — bitti**: yeni kabuğun `LowerHalf`'ı ve mineral `.glb`'si |
| `rock` | cevher kutusundaki taşlar | **Paket 4** |

## `workshop_room.gd`

| Fonksiyon | Ne yapıyor | Devir |
|---|---|---|
| `_build_shell` | duvarlar, zemin, tavan, derzler, süpürgelik, köşe dikmeleri, ön duvar ve kapı | **Paket 3 — bitti, silindi**: `scripts/station/hangar.gd` (`Hangar`) `.glb` modüllerini 0.72 m ızgarasına dizer |
| `_build_wall_props` | lumbozlar, borular, havalandırma, raf | **Paket 3 — bitti, silindi** (`Hangar`) |
| `_build_floor_props` | kasalar, cevher kutusu, yan kasa | **Paket 4** (Paket 3'te geçici olarak hangarın sol ve sağ alanına taşındı) |
| `_build_desk_props` | tezgâh eşyalarının yerleşimi | yerleşim mantığı **Kalır**; modeller **Paket 2 — bitti** (poster `POSTER_POS`) |
| `_build_environment` | ortam, ton eşleme, SSAO | **Kalır** |
| `_build_lights` | anahtar, dolgu, şerit, pencere, lumboz, kapı ve niş ışıkları | **Kalır** (Paket 3'te hangara göre yeniden dağıtıldı) |
| `_build_collisions`, `_prop_body`, `_box`, `_bounds` | çarpışma kutuları | **Kalır** (Paket 3'te hangar ölçülerine göre yeniden yazıldı) |
| `_build_camera`, `bench_transform`, `_build_player`, `place`, `_read_args`, `_maybe_capture`, `build`, `_ready` | kamera, oyuncu, yerleşim, araçlar | **Kalır** |

## Tabloda olmayan ama görsel üreten diğer dosyalar

| Dosya / fonksiyon | Ne yapıyor | Devir |
|---|---|---|
| `workbench.gd`: `_build_top`, `_build_fascia`, `_build_cabinet`, `_build_tool_rack`, `_build_legs`, `_bolt` | tezgâh gövdesi | **Paket 2 — bitti, silindi**: `assets/models/bench/workbench.glb` (`Tabletop`, `Body`); yalnızca durum ışığının `OmniLight3D` parıltısı kodda |
| `minerals.gd`: `specimen`, `add_prism`, `_cluster`, `_chunk`, `_matrix`, `_dodecahedron`, `_nodule`, `_rock_surface` ve yardımcıları | 8 mineral taşı | **Paket 1 — bitti**: üreticiler silindi, `specimen` `assets/models/minerals/*.glb` yükler (`tools/blender/build_minerals.py`) |
| `minerals.gd`: `crystal_material`, `rock_material`, `_pattern_material`, `_lapis_texture`, `_cloud_texture`, `_turquoise_texture`, `_malachite_bands`, `_noise_img` | mineral malzemeleri ve dokuları | **Paket 1 — bitti, silindi** (Blender'da bake) |
| `minerals.gd`: `ids`, `info`, `roll`, `rarity`, `rarity_tier`, `hint_color` | veri ve zar atma | **Kalır** |
| `geode_bench.gd`: `_new_geode` (kabuk mesh'i), `_decorate`, `_vein`, `_strip` (dikiş, damar ve benek desenleri) | kabuk görünüşü | **Paket 1 — bitti**: `_decorate` ve `_vein` silindi, desenler kabuk dokusuna bake edildi (`SEAM_SPOT`, `KNOT_SPOT`, `VEIN_SPOT` hizalı); `_strip` çatlak çizgisi için kalır |
| `geode_bench.gd`: `_place_marker`, `_crack_progress`, `_band`, `_branch`, `_scuff`, `_on_shell`, `_patch`, `_chips`, `_sparks`, `_apply_quality_look`, iç parıltı | çalışma zamanı efektleri | **Kalır** (`_apply_quality_look` `.glb` malzemesinin kopyası üzerinde çalışacak) |
| `workshop_hud.gd` | arayüz | **Kalır** |
