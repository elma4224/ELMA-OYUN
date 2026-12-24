# Karakterin yürüyüşünün ve yüzlerinin kaynakları

Oyunda hazır bir animasyon oynatılmıyor. Gerçek insanların hareket kayıtları ölçüldü: adımın boyu ve süresi, dizin, kalçanın, göğsün ve kolların ne zaman ne kadar döndüğü. Otuza yakın kaydın ortalaması üç tabloya yazıldı (`scripts/station/gait.gd`: yavaş yürüyüş, yürüyüş, koşu). Karakterin ayakları bu ölçülere göre yere basıyor. Zıplamadaki duruşlar da altı zıplama kaydına bakılarak ayarlandı (`PlayerBody.AIR_*`).

| Kayıt | Kimden | İzin |
|---|---|---|
| Yürüyen, koşan, zıplayan insanlar (hareket yakalama) | Carnegie Mellon Üniversitesi, Graphics Lab, mocap.cs.cmu.edu; BVH dosyalarına çeviren: Bruce Hahne (cgspeed) | Araştırmada ve satılan ürünlerde serbest, kaynağı anmaları isteniyor |
| Universal Animation Library, Standard (bir yürüyüş) | Quaternius | CC0 1.0 (serbest) |
| Başların insan modeli | MakeHuman topluluğu | CC0 1.0 (serbest) |

CMU'nun istediği satır:

> The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.

Satılan oyunların dosyalarından hiçbir şey alınmadı.

Yeniden üretmek: `bash tools/people/get-motions.sh <klasör>`, sonra `python tools/people/gait.py <klasör>`. Zıplama ölçüleri: `python tools/people/gait.py <klasör> --jumps`.
