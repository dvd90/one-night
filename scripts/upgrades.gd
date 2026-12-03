class_name Upgrades
extends RefCounted
## Node-free upgrade economy over the save dictionary. Owned levels are stored
## as repeated ids in save["upgrades"], so no schema change was needed.

const ALL: Array[UpgradeData] = [
	preload("res://data/upgrades/tougher.tres"),
	preload("res://data/upgrades/heavy_hands.tres"),
]


# reason: save data is heterogeneous JSON, so Variant values.
static func level(save: Dictionary[String, Variant], upgrade: UpgradeData) -> int:
	# reason: the owned list comes straight from JSON.
	var owned: Array = save.get("upgrades", [])
	return owned.count(String(upgrade.id))


## Price of the next level.
static func cost(upgrade: UpgradeData, current_level: int) -> int:
	return upgrade.base_cost * (current_level + 1)


## Spends flash and records the level. False (and no change) when maxed or
## unaffordable.
# reason: save data is heterogeneous JSON, so Variant values.
static func try_buy(save: Dictionary[String, Variant], upgrade: UpgradeData) -> bool:
	var current := level(save, upgrade)
	var price := cost(upgrade, current)
	if current >= upgrade.max_level or int(save["flash"]) < price:
		return false
	save["flash"] = int(save["flash"]) - price
	# reason: the owned list comes straight from JSON.
	var owned: Array = save.get("upgrades", [])
	owned.append(String(upgrade.id))
	save["upgrades"] = owned
	return true


## Total max-health bonus from everything owned.
# reason: save data is heterogeneous JSON, so Variant values.
static func health_bonus(save: Dictionary[String, Variant]) -> float:
	var total := 0.0
	for upgrade: UpgradeData in ALL:
		total += upgrade.health_per_level * float(level(save, upgrade))
	return total


## Damage multiplier from everything owned (1.0 = none).
# reason: save data is heterogeneous JSON, so Variant values.
static func damage_scale(save: Dictionary[String, Variant]) -> float:
	var total := 1.0
	for upgrade: UpgradeData in ALL:
		total += upgrade.damage_per_level * float(level(save, upgrade))
	return total
