# 音频资源配置文件
# 集中管理所有音频资源的路径，避免硬编码

# 资源路径常量
const AUDIO_ROOT: String = "res://assets/audio/"
const GAME_BGM_PATH: String = AUDIO_ROOT + "bgm/game_bgm.wav"
const CLICK_PATH: String = AUDIO_ROOT + "sfc/click.mp3"
const SUCCESS_PATH: String = AUDIO_ROOT + "sfc/success.wav"

# 加载音频资源
static func load_resources() -> Dictionary:
    var resources = {}
    var paths = {
        "game_bgm": GAME_BGM_PATH,
        "click": CLICK_PATH,
        "success": SUCCESS_PATH
    }
    for name in paths:
        var path = paths[name]
        var resource = load(path)
        if resource == null:
            push_error("Resource " + path + " not found")
        else:
            resources[name] = resource
    return resources
