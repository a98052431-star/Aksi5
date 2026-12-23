extends Node
## Root scene: boots the router into the main menu, or starts the headless
## smoke test when launched with `-- --smoke-test`.

func _ready() -> void:
	if "--smoke-test" in OS.get_cmdline_user_args():
		var t: Node = preload("res://scripts/main/SmokeTest.gd").new()
		t.name = "SmokeTest"
		get_tree().root.add_child.call_deferred(t)
		return
	Router.goto("menu")
