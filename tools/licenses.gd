extends SceneTree
## Writes the licence texts that have to travel with the game:
##   godot --headless --path . -s res://tools/licenses.gd -- <folder>
## tools/export.sh calls it, so LISANSLAR.txt lies beside the game in every zip.

const FONTS := {"Barlow": "OFL-Barlow.txt", "Patrick Hand": "OFL-PatrickHand.txt"}
const LINE := "\n\n----------------------------------------------------------------------\n\n"
const HEAD := """Jeot Kırıcı: kullanılan serbest işler ve izinleri

Oyunun modelleri, resimleri, besteleri ve ses efektleri bu oyun için yapıldı.
Aşağıdakiler başkalarının işidir ve izinleriyle kullanıldı:

- Godot Engine 4.8 ve içindeki kütüphaneler (metinler aşağıda)
- Yazı tipleri: Barlow ve Patrick Hand, SIL Open Font License 1.1 (metinler aşağıda)
- Piyano kayıtları: Salamander Grand Piano V3, Alexander Holm, CC BY 3.0
  https://creativecommons.org/licenses/by/3.0/
  Kayıtlar kısaltıldı, perdeleri ve tınıları değiştirildi, başka seslerle karıştırıldı.
- Orkestra kayıtları: VS Chamber Orchestra: Community Edition,
  Sam Gossner ve Simon Dalzell (org: Ivy Audio), CC0 1.0
- Oyuncunun başı MakeHuman topluluğunun insan modelinden biçimlendirildi, CC0 1.0
  https://github.com/makehumancommunity/mpfb2"""


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var path := (a[0] if a.size() > 0 else ".").path_join("LISANSLAR.txt")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		printerr("ERROR: cannot write %s" % path)
		quit(1)
		return
	f.store_string(text())
	f.close()
	print("OK: ", path)
	quit()


func text() -> String:
	var parts: Array[String] = [HEAD, "GODOT ENGINE\n\n" + Engine.get_license_text().strip_edges(), _libraries()]
	for n: String in FONTS:
		parts.append("%s\n\n%s" % [n.to_upper(), FileAccess.get_file_as_string("res://assets/fonts/" + FONTS[n]).strip_edges()])
	return LINE.join(parts) + "\n"


## Every library inside the engine: whose it is, under which licence, then the
## licences themselves.
func _libraries() -> String:
	var out: Array[String] = ["GODOT ENGINE: THIRD-PARTY COMPONENTS\n"]
	for c: Dictionary in Engine.get_copyright_info():
		out.append(c["name"])
		for p: Dictionary in c["parts"]:
			for who: String in p["copyright"]:
				out.append("    (c) " + who)
			out.append("    License: " + p["license"])
	var texts := Engine.get_license_info()
	for n: String in texts:
		out.append("\n%s\n\n%s" % [n.to_upper(), String(texts[n]).strip_edges()])
	return "\n".join(out)
