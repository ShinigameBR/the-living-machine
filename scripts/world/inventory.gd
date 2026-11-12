class_name Inventory
extends RefCounted
## Modelo de dados do inventário, independente da interface.
## A HUD apenas escuta `changed` e redesenha.

signal changed

const CAPACITY := 12
const DEFAULT_STACK := 99

var slots: Array[Dictionary] = []


func _init() -> void:
	for i in CAPACITY:
		slots.append({})


func stack_limit(item_id: String) -> int:
	# Núcleos são únicos: cada um ocupa um slot.
	if item_id == "nucleo":
		return 1
	return DEFAULT_STACK


func add_item(item_id: String, amount: int) -> int:
	var remaining := amount
	var limit := stack_limit(item_id)

	# Preenche pilhas existentes.
	for slot in slots:
		if remaining <= 0:
			break
		if slot.get("id", "") == item_id and slot["count"] < limit:
			var space: int = limit - int(slot["count"])
			var moved: int = mini(space, remaining)
			slot["count"] = int(slot["count"]) + moved
			remaining -= moved

	# Usa slots vazios.
	for slot in slots:
		if remaining <= 0:
			break
		if slot.is_empty():
			var moved: int = mini(limit, remaining)
			slot["id"] = item_id
			slot["count"] = moved
			remaining -= moved

	if remaining != amount:
		changed.emit()
	return remaining


func remove_item(item_id: String, amount: int) -> bool:
	if count(item_id) < amount:
		return false
	var remaining := amount
	for slot in slots:
		if remaining <= 0:
			break
		if slot.get("id", "") == item_id:
			var taken: int = mini(int(slot["count"]), remaining)
			slot["count"] = int(slot["count"]) - taken
			remaining -= taken
			if int(slot["count"]) <= 0:
				slot.clear()
	changed.emit()
	return true


func count(item_id: String) -> int:
	var total := 0
	for slot in slots:
		if slot.get("id", "") == item_id:
			total += int(slot["count"])
	return total


func is_full() -> bool:
	for slot in slots:
		if slot.is_empty():
			return false
	return true


func clear() -> void:
	for slot in slots:
		slot.clear()
	changed.emit()


func serialize() -> Array:
	var data := []
	for slot in slots:
		if slot.is_empty():
			data.append(null)
		else:
			data.append({"id": slot["id"], "count": int(slot["count"])})
	return data


func deserialize(data: Array) -> void:
	clear()
	for i in mini(data.size(), CAPACITY):
		var entry = data[i]
		if entry is Dictionary and entry.has("id"):
			slots[i] = {"id": str(entry["id"]), "count": int(entry.get("count", 1))}
	changed.emit()
