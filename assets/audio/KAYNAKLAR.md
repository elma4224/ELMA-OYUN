# Seslerin ve müziğin kaynakları

Besteler, düzenlemeler ve bütün ses efektleri bu oyun için yazıldı (`tools/music/pieces.py`, `tools/music/sfx.py`). Başka bir müzikten alıntı yok. Çalgıların sesi, izinli gerçek kayıtlardan geliyor:

| Kayıt | Kimden | İzin |
|---|---|---|
| VS Chamber Orchestra: Community Edition (yaylılar, tahta ve bakır üflemeliler, arp, marimba, glockenspiel, vurmalılar, org) | Sam Gossner, Simon Dalzell; org: Ivy Audio | CC0 1.0 (serbest) |
| Salamander Grand Piano V3 (piyano) | Alexander Holm | CC BY 3.0 (adını anmak gerekir) |

CC BY 3.0: https://creativecommons.org/licenses/by/3.0/ . Kayıtlar kısaltıldı, perdeleri ve tınıları değiştirildi, başka seslerle karıştırıldı.

Yeniden üretmek: `bash tools/music/get-samples.sh <klasör>`, sonra `JK_SAMPLES=<klasör> python tools/music/pieces.py <çıktı>` ve `... sfx.py <çıktı>`.
