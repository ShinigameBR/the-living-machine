extends SceneTree

func _init() -> void:
	for path in [
		"res://assets/megapack/open_book_mp_1.glb",
		"res://assets/megapack/notebook_1.glb",
		"res://assets/megapack/painting_1.glb",
		"res://assets/megapack/photo_frame_mp_1.glb",
		"res://assets/megapack/plate_mp_1.glb",
		"res://assets/megapack/elevator_sign_1.glb",
	]:
		var packed: PackedScene = load(path)
		if packed == null:
			print("MISSING ", path)
			continue
		var node := packed.instantiate()
		var aabb := AABB()
		var has_aabb := false
		var stack: Array[Node] = [node]
		print("\n=== ", path)
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			print("  ", n.get_class(), "  ", n.name)
			if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
				var box := (n as MeshInstance3D).mesh.get_aabb()
				if not has_aabb:
					aabb = box
					has_aabb = true
				else:
					aabb = aabb.merge(box)
			for child in n.get_children():
				stack.append(child)
		if has_aabb:
			print("  mesh AABB: ", aabb)
		node.free()
	quit()
