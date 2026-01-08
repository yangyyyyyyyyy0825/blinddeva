extends Node

# === 导出节点引用 ===
# 使用 @export var 通过编辑器拖拽引用，避免硬编码路径导致的空指针风险
@export var player: Node2D
@export var world: Node2D
@export var hud: Control
@export var input_handler: Node
@export var mistake_tracker: Node

# === 私有变量 ===
var obstacle_spawner: Node

# === Autoload 引用 ===
@onready var AudioManager = get_node("/root/AudioManager")
@onready var SceneManager = get_node("/root/SceneManager")

# === 游戏状态 ===
var game_started: bool = false
var game_paused: bool = false
var score: int = 0

# === 分数配置 ===
const SCORE_CLEAR_OBSTACLE: int = 20  # 清除障碍物得分
const SCORE_DODGE_OBSTACLE: int = 10  # 躲过障碍物得分

# === 生命周期 ===
func _ready() -> void:
	print("Game Session initialized")
	
	_setup_game()
	_start_game()

	# 在所有节点 ready 后再次连接信号，确保连接成功
	call_deferred("_ensure_signal_connections")

func _process(_delta: float) -> void:
	_handle_restart_input()  # 重启输入在任何时候都可以响应
	
	if game_started and not game_paused:
		_update_game(_delta)

# === 私有方法 ===
# 设置游戏
func _setup_game() -> void:
	# 获取World子节点
	if world:
		obstacle_spawner = world.get_node("ObstacleSpawner")

	# 确保所有必要节点都存在（使用警告而非错误，因为导出变量可能在编辑器中未分配）
	if not player:
		push_warning("GameSession: Player node not assigned in editor!")
	if not world:
		push_warning("GameSession: World node not assigned in editor!")
	if not obstacle_spawner:
		push_warning("GameSession: ObstacleSpawner node not found in World!")
	if not hud:
		push_warning("GameSession: HUD node not assigned in editor!")
	if not input_handler:
		push_warning("GameSession: InputHandler node not assigned in editor!")
	if not mistake_tracker:
		push_warning("GameSession: MistakeTracker node not assigned in editor!")

	# 连接输入和失误追踪信号（检查是否已连接，避免重复连接）
	# input_handler.mistake_made.connect(mistake_tracker.add_mistake)  # 已移除，由 InputHandler 直接调用
	if player and mistake_tracker:
		if not player.collision_happened.is_connected(mistake_tracker.add_mistake):
			player.collision_happened.connect(mistake_tracker.add_mistake)
	
	if mistake_tracker:
		if not mistake_tracker.game_over_by_mistakes.is_connected(_on_game_over_by_mistakes):
			mistake_tracker.game_over_by_mistakes.connect(_on_game_over_by_mistakes)
	
	# 连接障碍物相关信号（检查是否已连接）
	if obstacle_spawner and obstacle_spawner.has_signal("obstacle_dodged"):
		if not obstacle_spawner.obstacle_dodged.is_connected(_on_obstacle_dodged):
			obstacle_spawner.obstacle_dodged.connect(_on_obstacle_dodged)

	# 可选：连接清除信号用于分数或效果
	# input_handler.obstacle_cleared.connect(_on_obstacle_cleared)

# 开始游戏
func _start_game() -> void:
	print("Game started!")
	game_started = true
	game_paused = false

	# 播放背景音乐
	if AudioManager:
		print("GameSession: Playing ambient music")
		AudioManager.stop_ambient()  # 确保停止之前的音乐
		AudioManager.play_ambient(AudioManager.GAME_BGM)
	else:
		push_warning("GameSession: AudioManager not available")

	# 启动场景流转
	if SceneManager:
		print("GameSession: Starting scene flow")
		SceneManager.start_scene_flow()
	else:
		push_warning("GameSession: SceneManager not available")

# 处理重启输入
func _handle_restart_input() -> void:
	if Input.is_action_just_pressed("restart_game"):  # R 键
		print("Restart key (R) pressed")
		restart_game()

# 更新游戏逻辑
func _update_game(_delta: float) -> void:
	# 这里可以添加游戏逻辑，比如：
	# - 生成障碍物
	# - 更新分数
	# - 检查碰撞等
	pass

# === 公共方法 ===
# 暂停游戏
func pause_game() -> void:
	if game_started:
		game_paused = true
		print("Game paused")

# 恢复游戏
func resume_game() -> void:
	if game_started:
		game_paused = false
		print("Game resumed")

# 重新开始游戏
func restart_game() -> void:
	print("Restarting game...")

	# 按照依赖顺序重置各个组件
	_reset_score()
	_reset_mistakes()
	_reset_player()
	_clear_obstacles()
	_reset_scene_manager()
	_restart_spawner()
	_start_game()
	
# 重置分数
func _reset_score() -> void:
	score = 0
	print("Score reset to 0")

# 重置失误计数
func _reset_mistakes() -> void:
	if mistake_tracker and mistake_tracker.has_method("reset_mistakes"):
		mistake_tracker.reset_mistakes()

# 重置场景管理器
func _reset_scene_manager() -> void:
	if SceneManager and SceneManager.has_method("reset_scene_manager"):
		SceneManager.reset_scene_manager()

# 重置玩家状态
func _reset_player() -> void:
	if not player:
		return

	# 重新启用玩家输入
	if player.has_method("set_game_over"):
		player.set_game_over(false)

	# 重置玩家位置
	if player.has_method("reset_player"):
		player.reset_player()
	else:
		# 手动重置玩家位置到中间轨道
		if player.has_property("current_track"):
			player.current_track = 1
		if player.has_property("horizontal_position"):
			player.horizontal_position = 150.0
		# 使用玩家的 _update_position 方法来正确设置位置
		if player.has_method("_update_position"):
			player._update_position()
		else:
			# 备用：直接设置位置，使用默认视口大小
			var viewport_size = get_viewport().get_visible_rect().size
			if viewport_size.y > 0:
				player.position.y = viewport_size.y * 0.5
			else:
				player.position.y = 300.0  # 默认值
			player.position.x = 150.0

# 清理世界中的剩余障碍物
func _clear_obstacles() -> void:
	if not world:
		return
	
	for child in world.get_children():
		if child.has_method("set_obstacle_type"):
			child.queue_free()

# 重启障碍物生成器
func _restart_spawner() -> void:
	if obstacle_spawner and obstacle_spawner.has_method("restart_spawning"):
		obstacle_spawner.restart_spawning()
	elif obstacle_spawner and obstacle_spawner.has_method("stop_spawning"):
		# 如果有stop_spawning方法，说明有公共接口
		pass  # 已经在初始化时自动启动

# 游戏结束
func game_over() -> void:
	game_started = false
	game_paused = true  # 暂停游戏以防止进一步更新

	# 禁用玩家输入和碰撞检测
	if player and player.has_method("set_game_over"):
		player.set_game_over(true)

	# 停止障碍物生成
	if obstacle_spawner and obstacle_spawner.has_method("stop_spawning"):
		obstacle_spawner.stop_spawning()
		print("GameSession: Obstacle spawning stopped")
	else:
		push_error("GameSession: Obstacle spawner not found or missing stop_spawning method")

	# 停止场景流转
	if SceneManager and SceneManager.has_method("stop_scene_flow"):
		SceneManager.stop_scene_flow()
	else:
		push_warning("GameSession: SceneManager not available or missing stop_scene_flow method")

	# 停止背景音乐
	if AudioManager:
		AudioManager.stop_ambient()

	print("Game Over! Final score: ", score)
	# TODO: 显示游戏结束界面、重启按钮等

# 确保信号连接（延迟调用）
func _ensure_signal_connections() -> void:
	# 检查并重新连接信号（静默执行）
	if player and mistake_tracker:
		if not player.collision_happened.is_connected(mistake_tracker.add_mistake):
			player.collision_happened.connect(mistake_tracker.add_mistake)

	if mistake_tracker:
		if not mistake_tracker.game_over_by_mistakes.is_connected(_on_game_over_by_mistakes):
			mistake_tracker.game_over_by_mistakes.connect(_on_game_over_by_mistakes)
			
	if obstacle_spawner and obstacle_spawner.has_signal("obstacle_dodged"):
		if not obstacle_spawner.obstacle_dodged.is_connected(_on_obstacle_dodged):
			obstacle_spawner.obstacle_dodged.connect(_on_obstacle_dodged)

# 由失误触发的游戏结束
func _on_game_over_by_mistakes() -> void:
	print("Game Over by mistakes! Total mistakes: ", mistake_tracker.get_mistake_count())
	game_over()

# 障碍物成功躲过时加分
func _on_obstacle_dodged() -> void:
	# 只在游戏进行中且未暂停时加分
	if game_started and not game_paused and not is_game_over():
		add_score(SCORE_DODGE_OBSTACLE)
		print("Score +", SCORE_DODGE_OBSTACLE, " for dodging obstacle")

# 检查游戏是否结束
func is_game_over() -> bool:
	return not game_started and game_paused

# 获取清除障碍物得分
func get_clear_obstacle_score() -> int:
	return SCORE_CLEAR_OBSTACLE

# 获取躲过障碍物得分
func get_dodge_obstacle_score() -> int:
	return SCORE_DODGE_OBSTACLE

# 增加分数
func add_score(points: int) -> void:
	score += points
	print("Score: ", score)
