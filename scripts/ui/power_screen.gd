class_name PowerScreen
extends UiScreen
## The power unit by the lockers: how much is left and what to feed it.

var state: GameState
var _in: VBoxContainer


func setup(p_state: GameState) -> void:
	state = p_state
	make_sheet("Enerji ünitesi", Vector2(660, 420))
	_in = UiKit.column(14)
	_in.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_in)
	refresh()


func refresh() -> void:
	UiKit.clear(_in)
	var g := UiKit.gauge(state.energy, 560, GameState.LOW)
	g.custom_minimum_size.y = 30
	_in.add_child(UiKit.row(14, [UiKit.mark("bolt", 34), UiKit.heading("%d" % roundi(state.energy * 100.0), 44), UiKit.text("/ 100", 20, UiKit.INK_SOFT)]))
	_in.add_child(g)
	_in.add_child(UiKit.para("Azalınca ışıklar kısılır, makineler yavaşlar. Durmazlar." if state.energy >= GameState.LOW else "Işıklar kısık, makineler yavaş. Bir iki kuvars yeter.", 18, UiKit.INK_SOFT))
	var full := state.energy >= 0.995
	var n := state.count(&"quartz")
	_in.add_child(_feed("min_quartz", "Beyaz kuvars", "%d tane var, biri 22 birim" % n, "quartz", n > 0 and not full))
	if state.powder > 0 or state.has_tool("vacuum"):
		_in.add_child(_feed("min_amethyst", "Kristal tozu", "%d ölçü var, biri 5 birim" % state.powder, "powder", state.powder > 0 and not full))
	elif n == 0:
		_in.add_child(UiKit.hand("Kuvars en çok gri kabuklardan çıkar."))


func _feed(pic: String, caption: String, note: String, kind: String, ok: bool) -> Control:
	var names := UiKit.column(-2, [UiKit.text(caption, 20, UiKit.INK, UiKit.STRONG), UiKit.text(note, 17, UiKit.INK_SOFT)])
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	var b := UiKit.button("Ver", func() -> void:
		if state.charge(kind):
			UiSounds.play("charge")
		refresh())
	b.disabled = not ok
	b.custom_minimum_size.x = 110
	return UiKit.row(14, [UiKit.picture(pic, 58), UiKit.grow(names), b])
