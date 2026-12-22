class_name MemoryScreen
extends UiScreen
## One memory as a printed card: the picture, whose it is, and what it says.

var state: GameState


func setup(p_state: GameState, id: String) -> void:
	state = p_state
	make_sheet("Bir anı", Vector2(1060, 610))
	body.add_child(UiKit.fill(MemoryScreen.card(id, state.memories.get(id, "open"), 530.0)))


## The card itself, also used in the notebook and the archive.
static func card(id: String, status: String, picture := 420.0) -> Control:
	var d := MemoryData.info(id)
	picture /= pow(UiKit.text_scale, 1.7)              # larger letters need the room
	var h := UiKit.row(28)
	var closed := status == "found"
	var tex := UiKit.memory_pic(id)
	if tex != null and not closed:
		var hold := UiKit.boxed(UiKit.card_box(Vector2(9, 9)), UiKit.image(tex, picture))
		hold.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(hold)
	elif closed:
		var im := UiKit.image(UiKit.pic("shell_ani_tasi"), picture * 0.7)
		im.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(im)
	var v := UiKit.column(8)
	if closed:
		v.add_child(UiKit.heading("Açılmamış taş", 32))
		v.add_child(UiKit.para("Sesi çok kısık. Laboratuvardaki kristal okuyucu lazım.", 20))
		h.add_child(UiKit.grow(v))
		return h
	var who := VisitData.who(d["owner"])
	v.add_child(UiKit.heading(d["title"], 34, UiKit.INK))
	v.add_child(UiKit.text("%s anlatıyor" % who["name"], 18, UiKit.SPEAKER[d["owner"]], UiKit.STRONG))
	v.add_child(UiKit.rule())
	v.add_child(UiKit.hand(d["text"], 24, UiKit.INK))
	v.add_child(UiKit.gap())
	if status == "given":
		v.add_child(UiKit.stamp("Sahibinde", UiKit.PURPLE, -5.0, 22))
	else:
		v.add_child(UiKit.para("Taş sende. %s geldiğinde geri verebilirsin." % who["name"], 17, UiKit.INK_SOFT))
	h.add_child(UiKit.grow(v))
	return h
