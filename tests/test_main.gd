extends RefCounted

func test_main_scene_has_title() -> bool:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	var title := scene.get_node_or_null("Title") as Label
	var ok := scene.get_script() != null and title != null and title.text == "Elma Oyun"
	scene.free()
	return ok
