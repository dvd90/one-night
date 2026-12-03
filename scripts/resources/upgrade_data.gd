class_name UpgradeData
extends Resource
## One purchasable upgrade (GAME_DESIGN.md §10): bought with flash between
## runs, stacking per level.

@export var id: StringName = &"upgrade"
@export var display_name: String = "UPGRADE"
## Cost of level 1; each further level costs this much more.
@export var base_cost: int = 40
@export var max_level: int = 3
## Added to the player's max health per level.
@export var health_per_level: float = 0.0
## Added to the player's damage multiplier per level (0.1 = +10%).
@export var damage_per_level: float = 0.0
