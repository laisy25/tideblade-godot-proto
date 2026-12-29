extends SceneTree
## Optional documentation helper: open the real playable scene, wait a few
## seconds, then save the rendered frame as screenshot.png.

func _init() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	await create_timer(3.6).timeout
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var result := image.save_png("res://screenshot.png")
	print("screenshot result: %s (%dx%d)" % [result, image.get_width(), image.get_height()])
	quit()
