extends Control
## Title screen: play, spend banked flash on upgrades, PS1/screenshake toggles,
## quit (desktop).

const ARENA_SCENE := "res://scenes/districts/docks_arena.tscn"

var _upgrade_buttons: Array[Button] = []

@onready var rows: VBoxContainer = $Rows
@onready var play_button: Button = $Rows/PlayButton
@onready var quit_button: Button = $Rows/QuitButton
@onready var flash_label: Label = $Rows/FlashLabel
@onready var snap_toggle: CheckButton = $Rows/SnapToggle
@onready var affine_toggle: CheckButton = $Rows/AffineToggle
@onready var shake_toggle: CheckButton = $Rows/ShakeToggle


func _ready() -> void:
	Game.change_state(Game.State.MENU)
	play_button.pressed.connect(_on_play)
	quit_button.pressed.connect(_on_quit)
	quit_button.visible = not OS.has_feature("web")
	_build_upgrade_buttons()
	_refresh_shop()
	snap_toggle.button_pressed = bool(Config.get_setting(&"ps1/vertex_snap"))
	affine_toggle.button_pressed = bool(Config.get_setting(&"ps1/affine_mapping"))
	shake_toggle.button_pressed = bool(Config.get_setting(&"camera/screenshake"))
	snap_toggle.toggled.connect(
		func(on: bool) -> void: Config.set_setting(&"ps1/vertex_snap", on)
	)
	affine_toggle.toggled.connect(
		func(on: bool) -> void: Config.set_setting(&"ps1/affine_mapping", on)
	)
	shake_toggle.toggled.connect(
		func(on: bool) -> void: Config.set_setting(&"camera/screenshake", on)
	)
	play_button.grab_focus()


func _on_play() -> void:
	Game.change_state(Game.State.DISTRICT)
	var err := get_tree().change_scene_to_file(ARENA_SCENE)
	if err != OK:
		push_error("Failed to load arena scene (error %d)" % err)


func _on_quit() -> void:
	get_tree().quit()


func _build_upgrade_buttons() -> void:
	for upgrade: UpgradeData in Upgrades.ALL:
		var button := Button.new()
		button.pressed.connect(_on_buy.bind(upgrade))
		rows.add_child(button)
		rows.move_child(button, play_button.get_index() + 1 + _upgrade_buttons.size())
		_upgrade_buttons.append(button)


func _refresh_shop() -> void:
	var save := SaveManager.load_game()
	var flash := int(save["flash"])
	flash_label.text = "FLASH BANKED: %d" % flash
	for i: int in Upgrades.ALL.size():
		var upgrade := Upgrades.ALL[i]
		var owned := Upgrades.level(save, upgrade)
		var button := _upgrade_buttons[i]
		if owned >= upgrade.max_level:
			button.text = "%s  MAX" % upgrade.display_name
			button.disabled = true
		else:
			var price := Upgrades.cost(upgrade, owned)
			button.text = "%s  %d/%d  BUY %d" % [
				upgrade.display_name, owned, upgrade.max_level, price
			]
			button.disabled = flash < price


func _on_buy(upgrade: UpgradeData) -> void:
	var save := SaveManager.load_game()
	if Upgrades.try_buy(save, upgrade):
		SaveManager.save_game(save)
	_refresh_shop()
	play_button.grab_focus()
