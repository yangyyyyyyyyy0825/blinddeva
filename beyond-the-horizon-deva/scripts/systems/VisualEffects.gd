extends Node
class_name VisualEffects

# === 常量 (Constants) ===
const PLAYER_VISIBILITY_RADIUS_MULTIPLIER: float = 9.0  # 九倍玩家宽度

# === 导出变量 (Exported Variables) ===
@export var clear_effect_scene: PackedScene
@export var collision_effect_scene: PackedScene
@export var player_width: float = 35.0  # 玩家宽度，用于计算可见范围
@export var light_color: Color = Color("#fff3a0")
@export var player_path: NodePath = "Player"
@export var fog_rect_path: NodePath = "FogLayer/FogRect"

# === 私有变量 (Private Variables) ===
var _flash_layer: CanvasLayer
var _flash_rect: ColorRect
var _fog_rect: ColorRect
var _fog_material: ShaderMaterial
var _player: Node2D
var _viewport_size: Vector2
var _last_player_position: Vector2
var _last_viewport_size: Vector2

# === 初始化 ===
func _ready() -> void:
	_setup_references()
	_setup_flash_effect()
	_setup_fog_shader()

# 设置引用
func _setup_references() -> void:
	# 查找现有节点
	_player = get_parent().get_node(player_path)
	_fog_rect = get_parent().get_node(fog_rect_path)

	if not _player:
		push_error("VisualEffects: Player node not found!")
	if not _fog_rect:
		push_error("VisualEffects: FogRect node not found!")

	# 获取视口大小
	_viewport_size = get_viewport().get_visible_rect().size

	# 连接视口大小改变信号
	get_viewport().size_changed.connect(_on_viewport_size_changed)

# 设置闪屏效果
func _setup_flash_effect() -> void:
	_flash_layer = CanvasLayer.new()
	_flash_layer.layer = 10  # 高层级，确保在UI之上
	get_parent().call_deferred("add_child", _flash_layer)

	_flash_rect = ColorRect.new()
	_flash_rect.color = Color.TRANSPARENT
	_flash_rect.size = _viewport_size
	_flash_layer.call_deferred("add_child", _flash_rect)

# 设置迷雾着色器
func _setup_fog_shader() -> void:
	if not _fog_rect:
		return

	# 创建着色器材质
	_fog_material = ShaderMaterial.new()
	_fog_material.shader = load("res://shaders/fog_of_war.gdshader")
	
	# 设置初始参数
	_update_fog_parameters()
	
	# 应用材质到 FogRect
	_fog_rect.material = _fog_material
	
	print("VisualEffects: Fog shader initialized with visibility radius: ", player_width * PLAYER_VISIBILITY_RADIUS_MULTIPLIER)

# 更新迷雾参数
func _update_fog_parameters() -> void:
	if not _fog_material or not _player or _viewport_size.x == 0 or _viewport_size.y == 0:
		return

	# 计算可见半径（两倍玩家宽度）
	var visibility_radius_pixels = player_width * PLAYER_VISIBILITY_RADIUS_MULTIPLIER

	# 将玩家位置转换为UV坐标 (0-1)
	var player_uv = _player.position / _viewport_size

	# 将可见半径转换为UV坐标（使用视口平均尺寸作为基准以保持圆形比例）
	var visibility_radius_uv = visibility_radius_pixels / ((_viewport_size.x + _viewport_size.y) * 0.5)

	# 计算视口宽高比
	var viewport_aspect = _viewport_size.x / _viewport_size.y

	# 设置着色器参数
	_fog_material.set_shader_parameter("player_uv_position", player_uv)
	_fog_material.set_shader_parameter("visibility_radius_uv", visibility_radius_uv)
	_fog_material.set_shader_parameter("viewport_aspect", viewport_aspect)

# === 公共接口 ===
# 显示清除特效
func show_clear_effect(position: Vector2) -> void:
	print("VisualEffects: Showing clear effect at position ", position)
	if not clear_effect_scene:
		push_error("VisualEffects: clear_effect_scene not assigned!")
		return

	var effect = clear_effect_scene.instantiate()
	if not effect:
		push_error("VisualEffects: Failed to instantiate clear effect")
		return
	if not (effect is GPUParticles2D):
		push_error("VisualEffects: Instantiated effect is not GPUParticles2D, type: " + str(effect.get_class()))
		effect.queue_free()
		return
	var particles = effect as GPUParticles2D
	get_parent().add_child(particles)
	particles.position = position
	particles.emitting = true
	print("VisualEffects: Clear effect instantiated at position ", position, ", emitting: ", particles.emitting)

	# 连接 finished 信号自动释放
	particles.finished.connect(func(): particles.queue_free())

# 显示碰撞特效
func show_collision_effect(position: Vector2) -> void:
	print("VisualEffects: Showing collision effect at position ", position)
	var effect_scene = collision_effect_scene if collision_effect_scene else clear_effect_scene
	if not effect_scene:
		push_error("VisualEffects: No collision or clear effect scene assigned!")
		return

	var effect = effect_scene.instantiate()
	if not effect:
		push_error("VisualEffects: Failed to instantiate collision effect")
		return
	if not (effect is GPUParticles2D):
		push_error("VisualEffects: Instantiated effect is not GPUParticles2D, type: " + str(effect.get_class()))
		effect.queue_free()
		return
	var particles = effect as GPUParticles2D
	get_parent().add_child(particles)
	particles.position = position
	particles.emitting = true
	print("VisualEffects: Collision effect instantiated at position ", position, ", emitting: ", particles.emitting)

	# 连接 finished 信号自动释放
	particles.finished.connect(func(): particles.queue_free())

# 显示失误特效（温和的白色边框闪烁）
func show_mistake_effect() -> void:
	if not _flash_rect:
		return

	# 设置为白色边框
	_flash_rect.color = Color.WHITE
	_flash_rect.modulate.a = 0.3

	# 创建定时器恢复透明
	var timer: SceneTreeTimer = get_tree().create_timer(0.15)
	timer.timeout.connect(func():
		_flash_rect.color = Color.TRANSPARENT
	)

# 更新迷雾半径
func update_fog_radius(radius: float) -> void:
	player_width = radius / PLAYER_VISIBILITY_RADIUS_MULTIPLIER
	_update_fog_parameters()

# === 每帧更新 ===
func _process(_delta: float) -> void:
	# 只有当玩家位置或视口大小改变时才更新迷雾参数
	if _player and (_player.position != _last_player_position or _viewport_size != _last_viewport_size):
		_last_player_position = _player.position
		_last_viewport_size = _viewport_size
		_update_fog_parameters()

# 视口大小改变回调
func _on_viewport_size_changed() -> void:
	_viewport_size = get_viewport().get_visible_rect().size
	if _flash_rect:
		_flash_rect.size = _viewport_size
	_update_fog_parameters()

# 清理粒子和定时器
func _cleanup_particle(particles: GPUParticles2D, _timer: Timer) -> void:
	if is_instance_valid(particles):
		particles.queue_free()

# 安全释放粒子
func _safe_queue_free(particles: GPUParticles2D) -> void:
	if is_instance_valid(particles):
		particles.queue_free()

# 粒子超时回调
func _on_particle_timeout(particles: GPUParticles2D) -> void:
	_safe_queue_free(particles)

# 粒子完成回调
func _on_particle_finished(particles: GPUParticles2D) -> void:
	_safe_queue_free(particles)
