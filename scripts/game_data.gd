class_name GameData
extends RefCounted

const TILE_SIZE: int = 16
const GRID_COLS: int = 16
const GRID_ROWS: int = 12
const VIEWPORT_W: int = 256
const VIEWPORT_H: int = 192
const UI_SCALE: float = 4.0
const UI_W: int = 1024
const UI_H: int = 768

const PLAYABLE_MIN_ROW: int = 2
const PLAYABLE_MAX_ROW: int = 9
const BASE_END_COL: int = 1
const SHOP_ZONE_COL: int = 2
const BUILD_MIN_COL: int = 3
const BUILD_MAX_COL: int = 12
const SPAWN_MIN_COL: int = 13

const PREP_DURATION: float = 30.0
const INITIAL_PAPERCLIPS: int = 60
const INITIAL_BASE_HP: int = 100

enum Difficulty {
	NORMAL,
	HARD,
}

const DIFFICULTY_DEFS: Dictionary = {
	Difficulty.NORMAL: {
		"name": "Normal",
		"hp_exp": 1.45,
		"dmg_exp": 1.25,
	},
	Difficulty.HARD: {
		"name": "Hard",
		"hp_exp": 1.70,
		"dmg_exp": 1.40,
	},
}

enum DefenseType {
	SHARPENER,
	NEEDLE_CANNON,
	HOLE_PUNCH,
	ERASER_WALL,
	GLUE_TRAP,
	GLUE_REPAIR,
}

enum EnemyType {
	PAPER_BALL,
	BOOK,
	SCISSORS,
	BOARD_ERASER,
}

enum EnemyTrait {
	NONE,
	EMPOWERED,
	ARMORED,
	SWIFT,
	VOLATILE,
}

const TRAIT_COLORS: Dictionary = {
	EnemyTrait.EMPOWERED: Color("#e63946"),
	EnemyTrait.ARMORED: Color("#4cc9f0"),
	EnemyTrait.SWIFT: Color("#ffd166"),
	EnemyTrait.VOLATILE: Color("#f77f00"),
}

const DEFENSE_ORDER: Array[int] = [
	DefenseType.SHARPENER,
	DefenseType.NEEDLE_CANNON,
	DefenseType.HOLE_PUNCH,
	DefenseType.GLUE_REPAIR,
	DefenseType.ERASER_WALL,
	DefenseType.GLUE_TRAP,
]

const DEFENSE_DEFS: Dictionary = {
	DefenseType.SHARPENER: {
		"name": "Sharpener",
		"short": "RPD",
		"cost": 15,
		"upg_base": 12,
		"hp": 45.0,
		"fire_rate": 4.2,
		"damage": 3.5,
		"proj_speed": 135.0,
		"color": Color("#e07a5f"),
	},
	DefenseType.NEEDLE_CANNON: {
		"name": "Needle Cannon",
		"short": "NDL",
		"cost": 25,
		"upg_base": 20,
		"hp": 65.0,
		"fire_rate": 1.35,
		"damage": 11.0,
		"proj_speed": 115.0,
		"pierce": 2,
		"color": Color("#3d5a80"),
	},
	DefenseType.HOLE_PUNCH: {
		"name": "Hole Punch",
		"short": "HVY",
		"cost": 45,
		"upg_base": 35,
		"hp": 90.0,
		"fire_rate": 0.45,
		"damage": 34.0,
		"proj_speed": 90.0,
		"knockback": 10.0,
		"color": Color("#6d597a"),
	},
	DefenseType.ERASER_WALL: {
		"name": "Eraser Wall",
		"short": "BLK",
		"cost": 20,
		"upg_base": 15,
		"hp": 200.0,
		"fire_rate": 0.0,
		"damage": 0.0,
		"color": Color("#f4a261"),
	},
	DefenseType.GLUE_TRAP: {
		"name": "Glue Trap",
		"short": "TRP",
		"cost": 18,
		"upg_base": 14,
		"hp": 110.0,
		"fire_rate": 2.0,
		"damage": 4.5,
		"slow_factor": 0.70,
		"color": Color("#90be6d"),
	},
	DefenseType.GLUE_REPAIR: {
		"name": "Glue Repair",
		"short": "REP",
		"cost": 35,
		"upg_base": 25,
		"hp": 80.0,
		"fire_rate": 1.0,
		"heal": 8.0,
		"radius": 1,
		"color": Color("#48cae4"),
	},
}

const ENEMY_DEFS: Dictionary = {
	EnemyType.PAPER_BALL: {
		"name": "Paper Ball",
		"hp": 14.0,
		"speed": 23.0,
		"reward": 3,
		"score": 10,
		"dps": 8.0,
		"barrier_mult": 1.0,
		"base_damage": 10,
		"size": Vector2(8, 8),
		"lanes": 1,
		"color": Color("#d8d2c5"),
	},
	EnemyType.BOOK: {
		"name": "Book",
		"hp": 85.0,
		"speed": 8.0,
		"reward": 10,
		"score": 50,
		"dps": 14.0,
		"barrier_mult": 1.0,
		"base_damage": 20,
		"size": Vector2(12, 13),
		"lanes": 1,
		"color": Color("#457b9d"),
	},
	EnemyType.SCISSORS: {
		"name": "Scissors",
		"hp": 36.0,
		"speed": 15.0,
		"reward": 7,
		"score": 25,
		"dps": 14.0,
		"barrier_mult": 2.6,
		"base_damage": 15,
		"size": Vector2(12, 10),
		"lanes": 1,
		"color": Color("#adb5bd"),
	},
	EnemyType.BOARD_ERASER: {
		"name": "Board Eraser",
		"hp": 320.0,
		"speed": 5.5,
		"reward": 45,
		"score": 250,
		"dps": 28.0,
		"barrier_mult": 1.4,
		"base_damage": 40,
		"size": Vector2(22, 28),
		"lanes": 2,
		"color": Color("#8d5b4c"),
	},
}

static func upgrade_cost(base_cost: int, level: int) -> int:
	return int(floor(float(base_cost) * pow(1.25, level)))

static func tile_to_world_center(col: int, row: int) -> Vector2:
	return Vector2(col * TILE_SIZE + TILE_SIZE * 0.5, row * TILE_SIZE + TILE_SIZE * 0.5)

static func world_to_tile(pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos.x / TILE_SIZE)), int(floor(pos.y / TILE_SIZE)))

static func is_playable_row(row: int) -> bool:
	return row >= PLAYABLE_MIN_ROW and row <= PLAYABLE_MAX_ROW

static func is_buildable_tile(tile: Vector2i) -> bool:
	return tile.x >= BUILD_MIN_COL and tile.x <= BUILD_MAX_COL and is_playable_row(tile.y)

static func make_cropped_atlas(tex_path: String) -> Texture2D:
	var tex := load(tex_path) as Texture2D
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null:
		return tex
	var used := img.get_used_rect()
	if used.size == Vector2i.ZERO:
		return tex
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = Rect2(used)
	return atlas
