extends Node

# === 信号 (Signals) ===
# 当失误计数更新时发出
signal mistakes_updated(count: int)
# 当失误达到阈值时触发游戏结束
signal game_over_by_mistakes()

# === 常量 (Constants) ===
# 失误阈值
const MISTAKE_THRESHOLD: int = 5

# === 私有变量 (Private Variables) ===
# 当前失误计数
var _mistake_count: int = 0
# 是否已经触发游戏结束
var _game_over_triggered: bool = false

# === 初始化 ===
func _ready() -> void:
	print("MistakeTracker initialized with threshold: ", MISTAKE_THRESHOLD)

# === 公共方法 ===
# 添加一次失误
func add_mistake() -> void:
	#print("MistakeTracker.add_mistake() called")
	if _game_over_triggered:
		print("Game over already triggered, ignoring mistake")
		return  # 已经触发游戏结束，不再计数

	_mistake_count += 1
	#print("Mistake added. Current count: ", _mistake_count, "/", MISTAKE_THRESHOLD)
	mistakes_updated.emit(_mistake_count)

	# 检查是否达到游戏结束阈值
	if _mistake_count >= MISTAKE_THRESHOLD and not _game_over_triggered:
		print("Mistake threshold reached! Emitting game_over_by_mistakes signal.")
		_game_over_triggered = true
		game_over_by_mistakes.emit()

# 获取当前失误计数
func get_mistake_count() -> int:
	return _mistake_count

# 重置失误计数（可选，用于重新开始游戏）
func reset_mistakes() -> void:
	_mistake_count = 0
	_game_over_triggered = false
	print("Mistakes reset to 0")
	mistakes_updated.emit(_mistake_count)
