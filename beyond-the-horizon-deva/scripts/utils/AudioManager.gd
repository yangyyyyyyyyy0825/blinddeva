extends Node

# AudioManager 单例 - 全局音频管理器
# 支持 2D 空间音效、背景环境音和 UI 非空间音效

@export var config_path: String = "res://config/audio_config.gd"
# 调试模式
@export var DEBUG_MODE: bool = true

# 音效资源映射 - 从配置文件加载
var SOUND_RESOURCES: Dictionary = {}

# AudioBus 名称常量
const BUS_MASTER: String = "Master"
const BUS_AMBIENT: String = "Ambient"
const BUS_SFX: String = "SFX"

# 对象池设置
const POOL_SIZE: int = 10

# 音效资源名称常量
const GAME_BGM: String = "game_bgm"
const CLICK: String = "click"
const SUCCESS: String = "success"



# 节点引用
var _ambient_player: AudioStreamPlayer = null
var _sfx_pool: Array[AudioStreamPlayer2D] = []
var _available_players: Array[AudioStreamPlayer2D] = []

func _ready() -> void:
	print("AudioManager: Initializing...")
	# 从配置文件加载音频资源
	var config = load(config_path)
	if config == null:
		push_error("AudioManager: Failed to load config at " + config_path)
		return
	SOUND_RESOURCES = config.load_resources()
	print("AudioManager: Loaded sound resources: ", SOUND_RESOURCES.keys())

	_setup_audio_buses()
	_setup_ambient_player()
	_setup_sfx_pool()
	print("AudioManager: Initialization complete")

# 设置音频总线
func _setup_audio_buses() -> void:
	var bus_count: int = AudioServer.bus_count

	# 验证并创建总线，确保参数一致性
	for bus_name in [BUS_AMBIENT, BUS_SFX]:
		var bus_idx = AudioServer.get_bus_index(bus_name)
		if bus_idx == -1:
			bus_idx = bus_count
			AudioServer.add_bus(bus_count)
			AudioServer.set_bus_name(bus_count, bus_name)
			bus_count += 1
		# 直接设置目标音量
		AudioServer.set_bus_volume_db(
			AudioServer.get_bus_index(bus_name),
			linear_to_db(1.0)
		)

# 设置背景音乐播放器
func _setup_ambient_player() -> void:
	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.bus = BUS_AMBIENT
	_ambient_player.volume_db = 0.0
	add_child(_ambient_player)

# 设置音效对象池
func _setup_sfx_pool() -> void:
	for i: int in range(POOL_SIZE):
		var player: AudioStreamPlayer2D = AudioStreamPlayer2D.new()
		player.bus = BUS_SFX
		player.volume_db = 0.0
		player.finished.connect(_on_sfx_finished.bind(player))
		add_child(player)
		_sfx_pool.append(player)
		_available_players.append(player)

# 淡入音量
func fade_in_volume(player, target_volume: float, duration: float) -> void:
	var tween = create_tween()
	tween.tween_property(player, "volume_db", linear_to_db(target_volume), duration)
	
# 淡出音量
func fade_out_volume(player, target_volume: float, duration: float) -> void:
	var db = linear_to_db(max(target_volume, 0.0001))  # 避免 -inf 导致 NaN
	var tween = create_tween()
	tween.tween_property(player, "volume_db", db, duration)

# 播放触发式音效
func play_sound(sound_name: String, position: Vector2 = Vector2.ZERO) -> void:
	if not SOUND_RESOURCES.has(sound_name):
		push_warning("AudioManager: Unknown sound name '%s'" % sound_name)
		return

	if _available_players.is_empty():
		push_warning("AudioManager: No available AudioStreamPlayer2D in pool")
		return

	var player: AudioStreamPlayer2D = _available_players.pop_back()
	player.stream = SOUND_RESOURCES[sound_name]
	player.position = position
	player.volume_db = 0.0  # 音效直接满音量
	if DEBUG_MODE:
		print("Playing sound: ", sound_name)
	player.play()

# 播放持续的背景/环境音
func play_ambient(sound_name: String) -> void:
	if not SOUND_RESOURCES.has(sound_name):
		push_warning("AudioManager: Unknown sound name '%s'" % sound_name)
		return

	if DEBUG_MODE:
		print("Playing ambient: ", sound_name)

	if _ambient_player.playing:
		fade_out_volume(_ambient_player, 0.0, 0.5)
		_ambient_player.stop()

	_ambient_player.stream = SOUND_RESOURCES[sound_name]
	_ambient_player.volume_db = -80.0  # 从静音开始
	fade_in_volume(_ambient_player, 1.0, 0.5)  # 淡入到满音量
	_ambient_player.play()

# 调整主音量 (0.0 - 1.0)
func set_master_volume(volume: float) -> void:
	var db: float = linear_to_db(clamp(volume, 0.0, 1.0))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_MASTER), db)

# 调整音效音量 (0.0 - 1.0)
func set_sfx_volume(volume: float) -> void:
	var db: float = linear_to_db(clamp(volume, 0.0, 1.0))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_SFX), db)

# 音效播放完成回调
func _on_sfx_finished(player: AudioStreamPlayer2D) -> void:
	player.stop()
	_available_players.append(player)

# 停止所有音效
func stop_all_sfx() -> void:
	for player: AudioStreamPlayer2D in _sfx_pool:
		player.stop()
		if not _available_players.has(player):
			_available_players.append(player)

# 停止背景音乐
func stop_ambient() -> void:
	if _ambient_player:
		fade_out_volume(_ambient_player, 0.0, 0.5)
		_ambient_player.stop()

# 获取当前主音量 (0.0 - 1.0)
func get_master_volume() -> float:
	var db: float = AudioServer.get_bus_volume_db(AudioServer.get_bus_index(BUS_MASTER))
	return db_to_linear(db)

# 获取当前音效音量 (0.0 - 1.0)
func get_sfx_volume() -> float:
	var db: float = AudioServer.get_bus_volume_db(AudioServer.get_bus_index(BUS_SFX))
	return db_to_linear(db)

# 清理资源，避免内存泄漏
func _exit_tree() -> void:
	stop_all_sfx()
	stop_ambient()
	for child in get_children():
		child.queue_free()
