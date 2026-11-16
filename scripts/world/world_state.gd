class_name WorldState
extends RefCounted
## Única parte do jogo que vai para o arquivo de save: semente, chaves
## coletadas, inventário, vida e posição global do jogador.

signal inventory_changed
signal cores_changed(collected: int, total: int)

const SAVE_VERSION := 2
## Total planejado para o mundo atual. Deixa de ser uma constante: cada
## semente sorteia quantos núcleos existem, e o plano do mundo escreve aqui
## antes de qualquer coleta ou leitura da HUD.
const DEFAULT_TOTAL_CORES := 6

var world_seed: int = 0
var collected: Dictionary = {}
var inventory := Inventory.new()
var total_cores: int = DEFAULT_TOTAL_CORES
var cores_collected: int = 0
var health: float = 100.0
var elapsed: float = 0.0
var origin_offset := Vector3.ZERO
## O jogador começa desarmado; a pistola é encontrada no mundo.
var has_weapon := false


func _init(seed_value: int = 0) -> void:
	world_seed = seed_value
	inventory.changed.connect(func() -> void: inventory_changed.emit())


func reset(seed_value: int) -> void:
	world_seed = seed_value
	collected.clear()
	cores_collected = 0
	health = 100.0
	elapsed = 0.0
	origin_offset = Vector3.ZERO
	has_weapon = false
	inventory.clear()
	inventory_changed.emit()
	cores_changed.emit(cores_collected, total_cores)


## O plano do mundo sorteia o total a partir da semente; guardar no estado
## mantém HUD, sockets e save alinhados ao mesmo número.
func set_total_cores(value: int) -> void:
	total_cores = maxi(1, value)
	cores_changed.emit(cores_collected, total_cores)


func is_collected(key: String) -> bool:
	return collected.has(key)


func mark_collected(key: String) -> void:
	collected[key] = true


## Tenta mover um item do chão para o inventário. Se o inventário estiver
## cheio devolve false e o item permanece no chão.
func collect_item(key: String, item_id: String, amount: int) -> bool:
	if is_collected(key):
		return false
	if inventory.add_item(item_id, amount) > 0:
		return false
	mark_collected(key)
	return true


func collect_core(key: String) -> bool:
	if is_collected(key):
		return false
	if inventory.add_item("nucleo", 1) > 0:
		return false
	mark_collected(key)
	cores_collected += 1
	cores_changed.emit(cores_collected, total_cores)
	return true


func set_has_weapon(value: bool) -> void:
	if has_weapon == value:
		return
	has_weapon = value
	# O HUD escuta o estado: equipar a arma muda a linha de carga mesmo quando
	# a munição inicial não entra no inventário cheio.
	inventory_changed.emit()


func damage(amount: float) -> void:
	health = clampf(health - amount, 0.0, 100.0)


func heal(amount: float) -> void:
	health = clampf(health + amount, 0.0, 100.0)


func to_save(player_position: Vector3) -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"seed": world_seed,
		"collected": collected.keys(),
		"inventory": inventory.serialize(),
		"cores": cores_collected,
		"total_cores": total_cores,
		"health": health,
		"elapsed": elapsed,
		"has_weapon": has_weapon,
		"player": [player_position.x, player_position.y, player_position.z],
	}


func apply_save(data: Dictionary) -> void:
	var version := int(data.get("version", 1))
	world_seed = int(data.get("seed", world_seed))
	collected.clear()
	for key in data.get("collected", []):
		collected[str(key)] = true
	inventory.deserialize(data.get("inventory", []))
	# Saves antigos não tinham o campo: nesse caso o plano do mundo (mesma
	# semente) já definiu o total antes de apply_save.
	total_cores = int(data.get("total_cores", total_cores))
	cores_collected = int(data.get("cores", 0))
	health = float(data.get("health", 100.0))
	elapsed = float(data.get("elapsed", 0.0))
	# Saves da versão 1 sempre tinham a arma em punho.
	has_weapon = bool(data.get("has_weapon", version < 2))
	inventory_changed.emit()
	cores_changed.emit(cores_collected, total_cores)
