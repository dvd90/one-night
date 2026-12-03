extends "res://tests/lite_test.gd"


func _upgrade() -> UpgradeData:
	var upgrade := UpgradeData.new()
	upgrade.id = &"test"
	upgrade.base_cost = 40
	upgrade.max_level = 2
	return upgrade


func test_buy_spends_flash_and_raises_level() -> void:
	var save := SaveManager.default_save()
	save["flash"] = 100
	assert_true(Upgrades.try_buy(save, _upgrade()))
	assert_eq(int(save["flash"]), 60)
	assert_eq(Upgrades.level(save, _upgrade()), 1)


func test_each_level_costs_more() -> void:
	assert_eq(Upgrades.cost(_upgrade(), 0), 40)
	assert_eq(Upgrades.cost(_upgrade(), 1), 80)


func test_cannot_buy_when_broke_or_maxed() -> void:
	var save := SaveManager.default_save()
	save["flash"] = 39
	assert_false(Upgrades.try_buy(save, _upgrade()))
	assert_eq(int(save["flash"]), 39)
	save["flash"] = 1000
	assert_true(Upgrades.try_buy(save, _upgrade()))
	assert_true(Upgrades.try_buy(save, _upgrade()))
	assert_false(Upgrades.try_buy(save, _upgrade()), "max level is 2")
	assert_eq(int(save["flash"]), 1000 - 40 - 80)


func test_owned_upgrades_change_player_stats() -> void:
	var save := SaveManager.default_save()
	assert_eq(Upgrades.damage_scale(save), 1.0)
	assert_eq(Upgrades.health_bonus(save), 0.0)
	save["upgrades"] = ["tougher", "tougher", "heavy_hands"]
	assert_eq(Upgrades.health_bonus(save), 40.0)
	assert_true(is_equal_approx(Upgrades.damage_scale(save), 1.1))
