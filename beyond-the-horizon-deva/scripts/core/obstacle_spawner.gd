# 文件路径: scripts/core/ObstacleSpawner.gd
extends Node

# === 信号 (Signals) ===
# 当生成一个新障碍物时发出此信号（可用于扩展）
signal obstacle_spawned(obstacle)
# 当障碍物成功躲过时发出此信号
signal obstacle_dodged()

# === 导出变量 (Exported Variables) ===
# 在Inspector中可配置的障碍物场景
@export var obstacle_scene: PackedScene

# === 常量 (Constants) ===
# 障碍物生成的时间间隔（秒）
const SPAWN_INTERVAL: float = 2.0
# 三条轨道的相对位置（与Tracks.gd和PlayerController.gd保持一致）
const TRACK_Y_RATIOS: Array[float] = [0.25, 0.5, 0.75]

# === 私有变量 (Private Variables) ===
var _spawn_timer: Timer
## 上一次生成的轨道索引，避免连续在同一轨道生成
var _last_track_index: int = -1
## 基础生成间隔（秒）
var _base_spawn_interval: float = SPAWN_INTERVAL

# === 初始化 ===
func _ready() -> void:
	_setup_spawn_timer()
	_connect_scene_manager()

# === 私有方法 ===
func _setup_spawn_timer() -> void:
	# 创建一个新的计时器节点
	_spawn_timer = Timer.new()
	# 设置计时器的等待时间
	_spawn_timer.wait_time = SPAWN_INTERVAL
	# 设置为自动重启（即循环计时）
	_spawn_timer.autostart = true
	# 连接计时器的 "timeout" 信号到我们的生成函数
	_spawn_timer.timeout.connect(_on_spawn_timer_timeout)
	# 将计时器作为子节点添加到生成器，这样它会自动处理生命周期
	add_child(_spawn_timer)

func _on_spawn_timer_timeout() -> void:
	_spawn_obstacle()

func _on_obstacle_dodged() -> void:
	obstacle_dodged.emit()

func _spawn_obstacle() -> void:
	# 安全检查：确保已分配障碍物场景
	if obstacle_scene == null:
		push_warning("ObstacleSpawner: obstacle_scene is not assigned!")
		return

	# 从预设创建一个新的障碍物实例
	var new_obstacle := obstacle_scene.instantiate() as Node2D

	# 1. 设置生成位置：X在屏幕右侧外，Y在随机轨道上（避免连续同一轨道）
	var spawn_position := Vector2.ZERO
	var viewport_size: Vector2 = get_viewport().size
	spawn_position.x = viewport_size.x + 100 # 稍微在屏幕外右侧

	# 改进的随机轨道选择：避免连续在同一轨道生成
	var track_index = _select_random_track()
	var y_ratio: float = TRACK_Y_RATIOS[track_index]
	spawn_position.y = viewport_size.y * y_ratio

	new_obstacle.position = spawn_position

	# 2. 将新障碍物添加到生成器的父节点（即World场景）中
	get_parent().add_child(new_obstacle)

	# 连接障碍物的躲过信号（使用 CONNECT_REFERENCE_COUNTED 避免内存泄漏）
	if new_obstacle.has_signal("obstacle_dodged"):
		new_obstacle.obstacle_dodged.connect(_on_obstacle_dodged, CONNECT_REFERENCE_COUNTED)

	# 3. 发出信号
	obstacle_spawned.emit(new_obstacle)

## 选择随机轨道，避免连续在同一轨道生成
func _select_random_track() -> int:
	var available_tracks = []
	for i in range(TRACK_Y_RATIOS.size()):
		if i != _last_track_index:
			available_tracks.append(i)

	var selected_index = available_tracks.pick_random()
	_last_track_index = selected_index
	return selected_index

## 连接场景管理器信号
func _connect_scene_manager() -> void:
	var scene_manager = SceneManager
	if scene_manager:
		if not scene_manager.scene_changed.is_connected(_on_scene_changed):
			scene_manager.scene_changed.connect(_on_scene_changed)
		# 延迟一帧后更新，确保SceneManager已初始化
		call_deferred("_update_spawn_settings")
	else:
		push_warning("ObstacleSpawner: SceneManager not found")

## 场景变化时更新生成设置
func _on_scene_changed(scene_name: String, _duration: float) -> void:
	print("ObstacleSpawner: 场景变化 - %s, 调整生成参数" % scene_name)
	_update_spawn_settings()

## 根据当前场景更新生成设置
func _update_spawn_settings() -> void:
	var scene_manager = SceneManager
	if not scene_manager:
		return

	# 根据场景密度调整生成间隔（密度越高，间隔越短）
	var density = scene_manager.get_current_density()
	# 使用更线性的映射：密度0.3对应较长间隔，密度1.8对应较短间隔
	var new_interval = _base_spawn_interval * (2.0 - density * 0.8)  # 密度高时间隔短

	# 确保间隔在合理范围内，避免太慢或太快
	new_interval = clamp(new_interval, 0.8, 6.0)

	if _spawn_timer:
		_spawn_timer.wait_time = new_interval
		print("ObstacleSpawner: 生成间隔更新为 %.2f 秒 (密度: %.2f)" % [new_interval, density])

# === 公共方法 ===
# 停止障碍物生成
func stop_spawning() -> void:
	if _spawn_timer:
		_spawn_timer.stop()

# 重启障碍物生成
func restart_spawning() -> void:
	if _spawn_timer:
		_spawn_timer.start()
