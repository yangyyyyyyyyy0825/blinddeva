extends Node

## 场景管理系统
## 负责管理游戏场景的切换、配置解析和难度参数分发
## 使用信号驱动模式与其他系统解耦

# 信号定义
## 场景切换时发送，包含场景名称和持续时间
signal scene_changed(name: String, duration: float)

# 成员变量
## 场景配置数组，从 JSON 加载
var _scenes: Array = []
## 当前场景索引
var _current_scene_index: int = -1
## 上一次场景索引，避免连续选择同一场景
var _last_scene_index: int = -1
## 当前场景数据
var _current_scene: Dictionary = {}
## 难度乘数，用于手动调整难度
var _difficulty_multiplier: float = 1.0
## 场景计时器
var _scene_timer: Timer

func _ready() -> void:
	# 初始化计时器
	_scene_timer = Timer.new()
	_scene_timer.one_shot = true
	_scene_timer.timeout.connect(_on_scene_timer_timeout)
	add_child(_scene_timer)

	# 加载场景配置
	load_scenes_config()

## 加载并解析场景配置文件
## 使用 FileAccess 和 JSON 类安全解析
func load_scenes_config() -> void:
	var config_path = "res://resources/scenes_config.json"

	if not FileAccess.file_exists(config_path):
		push_error("场景配置文件不存在: " + config_path)
		return

	var file = FileAccess.open(config_path, FileAccess.READ)
	if file == null:
		push_error("无法打开场景配置文件: " + config_path)
		return

	var json_string = file.get_as_text()
	file.close()

	var json = JSON.new()
	var parse_result = json.parse(json_string)

	if parse_result != OK:
		push_error("JSON 解析失败: " + json.get_error_message())
		return

	var data = json.get_data()
	if not data is Array:
		push_error("场景配置必须是数组格式")
		return

	_scenes = data
	print("成功加载场景配置，共 %d 个场景" % _scenes.size())

## 开始场景流转
## 随机选择场景循环播放
func start_scene_flow() -> void:
	if _scenes.is_empty():
		push_error("没有场景配置，无法开始")
		return

	_current_scene_index = -1
	_next_random_scene()

## 停止场景流转
## 停止计时器，暂停场景切换
func stop_scene_flow() -> void:
	if _scene_timer:
		_scene_timer.stop()
	print("SceneManager: 场景流转已停止")

## 重置场景管理器状态
## 用于游戏重新开始时清理状态
func reset_scene_manager() -> void:
	_current_scene_index = -1
	_last_scene_index = -1
	_current_scene = {}
	if _scene_timer:
		_scene_timer.stop()
	print("SceneManager: 状态已重置")

## 获取当前激活的场景数据
## 返回包含场景信息的字典
func get_current_scene() -> Dictionary:
	return _current_scene.duplicate()

## 设置难度乘数
## multiplier: 难度调整系数，1.0 为标准难度
func set_difficulty_multiplier(multiplier: float) -> void:
	_difficulty_multiplier = clamp(multiplier, 0.1, 5.0)
	print("难度乘数设置为: %.2f" % _difficulty_multiplier)

## 获取当前场景的基准速度
## 考虑难度乘数
func get_current_base_speed() -> float:
	if _current_scene.is_empty():
		return 100.0
	return _current_scene.get("base_speed", 100.0) * _difficulty_multiplier

## 获取当前场景的密度
## 考虑难度乘数
func get_current_density() -> float:
	if _current_scene.is_empty():
		return 0.5
	return _current_scene.get("density", 0.5) * _difficulty_multiplier

## 获取当前场景的障碍物类型列表
func get_current_obstacles() -> Array:
	if _current_scene.is_empty():
		return []
	return _current_scene.get("obstacles", [])

## 检查场景流转是否正在进行
func is_scene_flow_active() -> bool:
	return _scene_timer.is_stopped() == false or _current_scene_index >= 0

## 获取场景进度状态信息
## 返回包含当前状态的字典，便于调试和UI显示
func get_scene_progress() -> Dictionary:
	var status = {
		"total_scenes": _scenes.size(),
		"current_index": _current_scene_index,
		"is_active": is_scene_flow_active(),
		"remaining_time": _scene_timer.time_left if not _scene_timer.is_stopped() else 0.0,
		"current_scene": _current_scene.duplicate()
	}
	return status

## 获取调试信息字符串
## 用于在控制台输出当前状态
func get_debug_info() -> String:
	var progress = get_scene_progress()
	var info = "SceneManager 状态:\n"
	info += "- 总场景数: %d\n" % progress.total_scenes
	info += "- 当前场景索引: %d\n" % progress.current_index
	info += "- 是否活跃: %s\n" % ("是" if progress.is_active else "否")
	info += "- 剩余时间: %.1f 秒\n" % progress.remaining_time
	if not progress.current_scene.is_empty():
		info += "- 当前场景: %s\n" % progress.current_scene.get("name", "未知")
		info += "- 基准速度: %.1f\n" % get_current_base_speed()
		info += "- 密度: %.2f\n" % get_current_density()
	return info

## 随机选择并切换到下一个场景
## 无限循环直到游戏结束，避免连续选择同一场景
func _next_random_scene() -> void:
	if _scenes.is_empty():
		push_error("没有场景配置，无法切换")
		return

	# 随机选择一个场景，避免连续选择同一场景
	var available_indices = []
	for i in range(_scenes.size()):
		if i != _last_scene_index:
			available_indices.append(i)

	var random_index = available_indices.pick_random()
	_current_scene_index = random_index
	_last_scene_index = random_index  # 记录本次选择的场景
	_current_scene = _scenes[_current_scene_index]

	var scene_name = _current_scene.get("name", "未知场景")
	var duration = _current_scene.get("duration", 10.0)

	# 发送场景切换信号
	scene_changed.emit(scene_name, duration)

	# 启动计时器
	_scene_timer.start(duration)

	print("随机切换到场景: %s, 持续时间: %.1f 秒" % [scene_name, duration])

## 场景计时器超时处理
func _on_scene_timer_timeout() -> void:
	_next_random_scene()

## 节点退出树时释放资源
func _exit_tree() -> void:
	if _scene_timer:
		_scene_timer.queue_free()
		_scene_timer = null
