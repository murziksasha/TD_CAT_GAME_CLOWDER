# Clowder: Alley Siege - Deterministic Local 2-Player Co-op Module
# Shared-screen 2-player co-op supporting Split Kibble (50/50 deterministic income split + transfer)
# or Shared Purse, with colored cat ownership (P1 Teal, P2 Orange) and full replay determinism.
class_name SimCoop
extends RefCounted

const VALID_KIBBLE_MODES: Array[String] = ["split", "shared"]

var enabled: bool = false
var kibble_mode: String = "split" # "split" | "shared"
var p1_kibble: int = 0
var p2_kibble: int = 0
var p1_hero_id: String = "mittens"
var p2_hero_id: String = "duchess"
var p1_towers_placed: int = 0
var p2_towers_placed: int = 0
var kibble_transfers: int = 0
var _odd_bit: int = 0 # Alternates 0/1 so odd Kibble income splits deterministically without loss

func reset() -> void:
	enabled = false
	kibble_mode = "split"
	p1_kibble = 0
	p2_kibble = 0
	p1_towers_placed = 0
	p2_towers_placed = 0
	kibble_transfers = 0
	_odd_bit = 0

func setup(starting_kibble: int, p_kibble_mode: String = "split", p_p1_hero: String = "mittens", p_p2_hero: String = "duchess") -> void:
	enabled = true
	var km := p_kibble_mode.to_lower()
	kibble_mode = km if km in VALID_KIBBLE_MODES else "split"
	p1_hero_id = p_p1_hero if not p_p1_hero.is_empty() else "mittens"
	p2_hero_id = p_p2_hero if not p_p2_hero.is_empty() else "duchess"
	p1_towers_placed = 0
	p2_towers_placed = 0
	kibble_transfers = 0
	_odd_bit = 0
	var half := starting_kibble / 2
	var rem := starting_kibble - (half * 2)
	p1_kibble = half + rem
	p2_kibble = half

func is_split() -> bool:
	return enabled and kibble_mode == "split"

func total_kibble() -> int:
	return p1_kibble + p2_kibble

func get_player_kibble(player_id: int) -> int:
	return p1_kibble if player_id == 1 else p2_kibble

func can_afford(player_id: int, amount: int) -> bool:
	if amount < 0:
		return false
	if not is_split():
		return total_kibble() >= amount
	return get_player_kibble(player_id) >= amount

func can_manage_tower(actor_id: int, owner_id: int) -> bool:
	if not enabled or kibble_mode == "shared" or actor_id <= 0:
		return true
	return actor_id == owner_id

func spend(player_id: int, amount: int) -> bool:
	if not can_afford(player_id, amount):
		return false
	if not is_split():
		var from_p1 := mini(p1_kibble, amount)
		p1_kibble -= from_p1
		p2_kibble = maxi(0, p2_kibble - (amount - from_p1))
		return true
	if player_id == 1:
		p1_kibble -= amount
	else:
		p2_kibble -= amount
	return true

func credit_player(player_id: int, amount: int) -> void:
	if amount <= 0:
		return
	if player_id == 1:
		p1_kibble += amount
	else:
		p2_kibble += amount

func distribute_income(amount: int) -> void:
	if amount <= 0:
		return
	var half := amount / 2
	var rem := amount - (half * 2)
	p1_kibble += half
	p2_kibble += half
	if rem > 0:
		if _odd_bit == 0:
			p1_kibble += rem
		else:
			p2_kibble += rem
		_odd_bit = 1 - _odd_bit

func sync_from_economy(economy_kibble: int) -> void:
	if not enabled:
		return
	var delta := economy_kibble - total_kibble()
	if delta > 0:
		distribute_income(delta)
	elif delta < 0:
		var loss := -delta
		var take1 := mini(p1_kibble, loss / 2)
		p1_kibble -= take1
		var rem := loss - take1
		var take2 := mini(p2_kibble, rem)
		p2_kibble -= take2
		var leftover := rem - take2
		if leftover > 0:
			p1_kibble = maxi(0, p1_kibble - leftover)

func transfer_kibble(from_player: int, to_player: int, amount: int) -> bool:
	if not enabled or amount <= 0 or from_player == to_player:
		return false
	if not (from_player in [1, 2]) or not (to_player in [1, 2]):
		return false
	if not is_split():
		return false
	if get_player_kibble(from_player) < amount:
		return false
	if from_player == 1:
		p1_kibble -= amount
		p2_kibble += amount
	else:
		p2_kibble -= amount
		p1_kibble += amount
	kibble_transfers += 1
	return true

func note_tower_placed(owner_id: int) -> void:
	if owner_id == 1:
		p1_towers_placed += 1
	elif owner_id == 2:
		p2_towers_placed += 1

func to_state_dict() -> Dictionary:
	return {
		"enabled": enabled,
		"kibble_mode": kibble_mode,
		"p1_kibble": p1_kibble,
		"p2_kibble": p2_kibble,
		"p1_towers_placed": p1_towers_placed,
		"p2_towers_placed": p2_towers_placed,
		"kibble_transfers": kibble_transfers,
		"odd_bit": _odd_bit
	}
