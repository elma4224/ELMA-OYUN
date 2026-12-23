class_name Kept
extends RefCounted
## What was loaded once stays loaded. A shader or a model that its last user
## lets go takes its programs on the graphics card along, and the next time it
## is needed the card has to build them again in the middle of the game: a
## hitch, and on some drivers worse than that.

static var _all := {}


static func shader(id: String) -> Shader:
	return _load("res://assets/shaders/%s.gdshader" % id) as Shader


static func scene(path: String) -> PackedScene:
	return _load(path) as PackedScene


static func _load(path: String) -> Resource:
	if not _all.has(path):
		_all[path] = load(path)
	return _all[path]
