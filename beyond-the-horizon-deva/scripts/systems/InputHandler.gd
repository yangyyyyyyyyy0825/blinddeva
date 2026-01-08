extends Node

# === 信号 (Signals) ===
# 当障碍物被成功清除时发出
signal obstacle_cleared(lane: int)
# 当发生失误时发出
signal mistake_made(lane: int)

# === 导出变量 (Exported Variables) ===
# 引用世界节点，用于获取障碍物
@export var world: Node2D
# 引用失误追踪器
@export var mistake_tracker: Node
# 引用游戏会话，用于检查游戏状态
@export var game_session: Node
# 引用视觉效果管理器
@export var visual_effects: Node
# 引用轨道节点，用于获取轨道配置
@export var tracks: Node
# 输入冷却时间（毫秒）
@export var input_cooldown: int = 100

# === 常量 (Constants) ===
# 轨道定义：0=顶部，1=中间，2=底部
const LANE_COUNT: int = 3
# 轨道容差（像素），用于判断障碍物是否在轨道上
const LANE_TOLERANCE: float = 50.0

# === 轨道配置 (Track Configuration) ===
# 轨道 Y 轴比率（从 Tracks 类获取）
var TRACK_Y_RATIOS: Array[float] = []

# === 私有变量 (Private Variables) ===
# 每个轨道独立的冷却时间（毫秒），避免高APM玩家按键失效
var _lane_cooldowns: Dictionary = {0: 0, 1: 0, 2: 0}

# === Autoload 引用 ===
@onready var AudioManager = get_node("/root/AudioManager")

# === 初始化 ===
func _ready() -> void:
	# 验证世界节点引用
	if not world:
		push_error("InputHandler: world node is not assigned!")
		return

	# 验证视觉效果引用
	if not visual_effects:
		print("InputHandler: visual_effects not assigned!")
	else:
		print("InputHandler: visual_effects assigned: ", visual_effects)

	# 获取Tracks节点（World的子节点）
	if not tracks:
		if world:
			tracks = world.get_node("Tracks")
		else:
			push_error("InputHandler: world node not assigned, cannot find Tracks!")

	# 从Tracks类获取轨道比率
	if tracks:
		TRACK_Y_RATIOS = tracks.track_y_ratios
	else:
		push_error("InputHandler: tracks node not found!")
		TRACK_Y_RATIOS = [0.25, 0.5, 0.75]  # 默认值

	# 启用未处理输入处理
	set_process_unhandled_input(true)

	print("InputHandler initialized with TRACK_Y_RATIOS: ", TRACK_Y_RATIOS)

# === 输入处理 ===
func _unhandled_input(event: InputEvent) -> void:
	# 检查游戏是否已结束
	if game_session and game_session.has_method("is_game_over"):
		if game_session.is_game_over():
			return  # 游戏结束时禁用输入

	var lane: int = -1

	# 检测按键输入
	if event.is_action_pressed("clear_top"):
		lane = 0
	elif event.is_action_pressed("clear_middle"):
		lane = 1
	elif event.is_action_pressed("clear_bottom"):
		lane = 2

	# 检查输入冷却（每个轨道独立冷却）
	if lane != -1:
		var current_time: int = Time.get_ticks_msec()
		if current_time - _lane_cooldowns[lane] < input_cooldown:
			return  # 冷却中，忽略输入

		_process_lane_input(lane)
		_lane_cooldowns[lane] = current_time

# === 私有方法 ===
# 处理轨道输入逻辑
func _process_lane_input(lane: int) -> void:
	var obstacles_in_lane: Array[Node2D] = _get_obstacles_in_lane(lane)

	if obstacles_in_lane.size() > 0:
		# 有障碍物，清除第一个
		var obstacle_to_clear: Node2D = obstacles_in_lane[0]
		var clear_position: Vector2 = obstacle_to_clear.position
		obstacle_to_clear.queue_free()
		print("Obstacle cleared in lane ", lane)
		obstacle_cleared.emit(lane)

		# 播放清除音效（2D空间音效）
		if AudioManager:
			AudioManager.play_sound(AudioManager.SUCCESS, Vector2.ZERO)

		# 显示清除特效
		if visual_effects and visual_effects.has_method("show_clear_effect"):
			visual_effects.show_clear_effect(clear_position)

		# 清除障碍物加分（只在游戏进行中）
		if game_session and game_session.has_method("add_score") and game_session.has_method("is_game_over"):
			if not game_session.is_game_over():
				var clear_score = ProjectSettings.get_setting("game/score_clear_obstacle", 20)
				game_session.add_score(clear_score)
				print("Score +", clear_score, " for clearing obstacle")
	else:
		# 无障碍物，失误
		#print("Mistake made in lane ", lane, " - calling mistake_tracker.add_mistake()")
		if mistake_tracker and mistake_tracker.has_method("add_mistake"):
			mistake_tracker.add_mistake()
		else:
			print("MistakeTracker not available or missing add_mistake method")
		mistake_made.emit(lane)

		# 显示失误特效
		if visual_effects and visual_effects.has_method("show_mistake_effect"):
			visual_effects.show_mistake_effect()

# 获取指定轨道上的障碍物列表
func _get_obstacles_in_lane(lane: int) -> Array[Node2D]:
	var obstacles: Array[Node2D] = []
	var viewport_height: float = get_viewport().size.y
	var target_y: float = TRACK_Y_RATIOS[lane] * viewport_height

	# 遍历世界节点的所有子节点，查找障碍物
	for child in world.get_children():
		if child is Node2D and child.has_method("set_obstacle_type"):  # 检查是否是障碍物节点
			var obstacle_y: float = child.position.y
			if abs(obstacle_y - target_y) <= LANE_TOLERANCE:
				obstacles.append(child)

	return obstacles
