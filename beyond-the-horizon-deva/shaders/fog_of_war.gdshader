shader_type canvas_item;

uniform vec2 player_uv_position; // 玩家位置的UV坐标 (0-1)
uniform float visibility_radius_uv; // 可见半径的UV坐标 (0-1)
uniform float viewport_aspect; // 视口宽高比 (width/height)

void fragment() {
    // 获取当前像素的UV坐标
    vec2 current_uv = UV;

    // 计算UV坐标的差异
    vec2 diff = current_uv - player_uv_position;

    // 调整坐标以保持圆形：将UV差异转换为像素比例差异
    // viewport_aspect = width/height
    // 我们需要 diff_pixel = diff_uv * pixel_scale
    // 为了圆形：length(diff_uv * vec2(viewport_aspect, 1.0)) * scale
    vec2 pixel_diff = diff * vec2(viewport_aspect, 1.0);

    // 计算当前像素到玩家中心的距离
    float distance = length(pixel_diff);

    // 如果距离小于可见半径，显示透明（可见）；否则显示纯黑色（遮挡）
    if (distance < visibility_radius_uv) {
        COLOR = vec4(0.0, 0.0, 0.0, 0.0); // 透明，显示底层内容
    } else {
        COLOR = vec4(0.0, 0.0, 0.0, 1.0); // 纯黑色，遮挡视野
    }
}
