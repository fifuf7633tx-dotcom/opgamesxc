extends Node

const PATH := "user://save.json"
var data := {
    "bots": 49, "difficulty": 1, "fps": 60, "quality": 1, "sens": 1.0, "sfx": 0.8,
    "char_color": [0.2, 0.6, 1.0], "kills": 0, "matches": 0, "wins": 0, "best": 0, "mode": "solo", "map": 0
}

func _ready() -> void:
    load_data()
    apply()

func load_data() -> void:
    if not FileAccess.file_exists(PATH):
        return
    var f := FileAccess.open(PATH, FileAccess.READ)
    var parsed = JSON.parse_string(f.get_as_text())
    if parsed is Dictionary:
        for k in parsed:
            data[k] = parsed[k]

func save_data() -> void:
    var f := FileAccess.open(PATH, FileAccess.WRITE)
    if f:
        f.store_string(JSON.stringify(data))

func apply() -> void:
    Engine.max_fps = int(data["fps"])
    AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(data["sfx"]), 0.001)))

func record_match(kills: int, placement: int, won: bool) -> void:
    data["kills"] = int(data["kills"]) + kills
    data["matches"] = int(data["matches"]) + 1
    if won:
        data["wins"] = int(data["wins"]) + 1
    var score := kills * 100 + maxi(0, 51 - placement) * 10 + (500 if won else 0)
    data["best"] = maxi(int(data["best"]), score)
    save_data()
