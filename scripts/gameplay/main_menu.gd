extends Control

const ModelS := preload("res://scripts/gameplay/character_model.gd")
const MAPS := ["Green Island", "Desert Ruins", "Snow Valley", "Urban Zone"]
const MODES := ["solo", "bots", "practice", "training"]
const MODE_NAMES := ["Solo Battle Royale", "Offline Bot Match", "Practice Mode", "Training Ground"]
const COLORS := [Color(0.2, 0.6, 1.0), Color(0.9, 0.25, 0.25), Color(0.25, 0.8, 0.4), Color(0.95, 0.75, 0.2), Color(0.7, 0.35, 0.9), Color(0.9, 0.9, 0.9)]

var main_box: VBoxContainer
var settings_box: VBoxContainer
var stats: Label
var char_mats: Array = []
var spin: Node3D
var preview_model
var mode_opt: OptionButton
var map_opt: OptionButton

func _ready() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    theme = _theme()
    var bg := ColorRect.new()
    bg.color = Color(0.04, 0.05, 0.08)
    bg.set_anchors_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    _preview()
    main_box = _panel()
    settings_box = _panel()
    settings_box.visible = false
    _build_main()
    _build_settings()

func _theme() -> Theme:
    var t := Theme.new()
    for st in ["normal", "hover", "pressed"]:
        var sb := StyleBoxFlat.new()
        sb.bg_color = {"normal": Color(0.1, 0.12, 0.18), "hover": Color(0.16, 0.3, 0.55), "pressed": Color(0.1, 0.2, 0.4)}[st]
        sb.set_corner_radius_all(6)
        sb.set_border_width_all(1)
        sb.border_color = Color(0.25, 0.4, 0.7)
        sb.content_margin_left = 14
        sb.content_margin_right = 14
        sb.content_margin_top = 10
        sb.content_margin_bottom = 10
        t.set_stylebox(st, "Button", sb)
    return t

func _panel() -> VBoxContainer:
    var v := VBoxContainer.new()
    v.set_anchors_preset(Control.PRESET_LEFT_WIDE)
    v.offset_left = 40
    v.offset_right = 440
    v.offset_top = 24
    v.offset_bottom = -24
    v.add_theme_constant_override("separation", 10)
    add_child(v)
    return v

func _btn(parent: Node, text: String, cb: Callable) -> Button:
    var b := Button.new()
    b.text = text
    b.pressed.connect(cb)
    parent.add_child(b)
    return b

func _build_main() -> void:
    var t := Label.new()
    t.text = "BATTLE ZONE 3D"
    t.add_theme_font_size_override("font_size", 44)
    t.add_theme_color_override("font_color", Color(0.4, 0.7, 1.0))
    main_box.add_child(t)
    stats = Label.new()
    main_box.add_child(stats)
    mode_opt = OptionButton.new()
    for n in MODE_NAMES:
        mode_opt.add_item(n)
    mode_opt.selected = maxi(0, MODES.find(str(Save.data["mode"])))
    main_box.add_child(mode_opt)
    var ml := Label.new()
    ml.text = "Select Map"
    main_box.add_child(ml)
    map_opt = OptionButton.new()
    for n in MAPS:
        map_opt.add_item(n)
    map_opt.selected = clampi(int(Save.data["map"]), 0, 3)
    map_opt.item_selected.connect(func(i):
        Save.data["map"] = i
        Save.save_data())
    main_box.add_child(map_opt)
    _btn(main_box, "PLAY", _play)
    _btn(main_box, "SETTINGS AND CHARACTER", func(): _show(true))
    _btn(main_box, "EXIT", func(): get_tree().quit())
    _refresh_stats()

func _refresh_stats() -> void:
    stats.text = "Matches %d    Wins %d    Kills %d    Best %d" % [
        int(Save.data["matches"]), int(Save.data["wins"]), int(Save.data["kills"]), int(Save.data["best"])]

func _show(s: bool) -> void:
    settings_box.visible = s
    main_box.visible = not s
    Save.save_data()

func _play() -> void:
    Save.data["mode"] = MODES[mode_opt.selected]
    Save.data["map"] = map_opt.selected
    Save.save_data()
    get_tree().change_scene_to_file("res://scenes/gameplay/gameplay.tscn")

func _opt(label: String, items: Array, key: String, values: Array) -> void:
    var l := Label.new()
    l.text = label
    settings_box.add_child(l)
    var o := OptionButton.new()
    for i in items:
        o.add_item(str(i))
    var idx := 0
    for vi in values.size():
        if float(values[vi]) == float(Save.data[key]):
            idx = vi
    o.selected = idx
    o.item_selected.connect(func(i):
        Save.data[key] = values[i]
        Save.apply())
    settings_box.add_child(o)

func _slider(label: String, key: String, lo: float, hi: float) -> void:
    var l := Label.new()
    l.text = label
    settings_box.add_child(l)
    var s := HSlider.new()
    s.min_value = lo
    s.max_value = hi
    s.step = 0.05
    s.value = float(Save.data[key])
    s.custom_minimum_size.y = 24
    s.value_changed.connect(func(v):
        Save.data[key] = v
        Save.apply())
    settings_box.add_child(s)

func _build_settings() -> void:
    _opt("Bots (Solo / Bot Match)", [10, 20, 30, 40, 49], "bots", [10, 20, 30, 40, 49])
    _opt("AI Difficulty", ["Easy", "Normal", "Hard"], "difficulty", [0, 1, 2])
    _opt("FPS", ["30", "45", "60"], "fps", [30, 45, 60])
    _opt("Graphics (Low = Performance Mode)", ["Low", "Medium", "High"], "quality", [0, 1, 2])
    _slider("Camera Sensitivity", "sens", 0.3, 3.0)
    _slider("Sound Volume", "sfx", 0.0, 1.0)
    var l := Label.new()
    l.text = "Character Color"
    settings_box.add_child(l)
    var row := HBoxContainer.new()
    for c in COLORS:
        var b := Button.new()
        b.custom_minimum_size = Vector2(44, 44)
        b.modulate = c
        b.pressed.connect(func():
            Save.data["char_color"] = [c.r, c.g, c.b]
            _paint(c))
        row.add_child(b)
    settings_box.add_child(row)
    _btn(settings_box, "BACK", func():
        _show(false)
        _refresh_stats())

func _paint(c: Color) -> void:
    for m in char_mats:
        m.albedo_color = c

func _preview() -> void:
    var cont := SubViewportContainer.new()
    cont.stretch = true
    cont.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
    cont.offset_left = -520
    cont.offset_right = -20
    cont.offset_top = 20
    cont.offset_bottom = -20
    add_child(cont)
    var vp := SubViewport.new()
    vp.own_world_3d = true
    vp.transparent_bg = true
    cont.add_child(vp)
    var we := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_CLEAR_COLOR
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.6, 0.65, 0.75)
    env.ambient_light_energy = 0.7
    we.environment = env
    vp.add_child(we)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-40, -30, 0)
    vp.add_child(sun)
    var cam := Camera3D.new()
    cam.position = Vector3(0, 1.1, 3.4)
    cam.rotation_degrees.x = -4
    vp.add_child(cam)
    spin = Node3D.new()
    vp.add_child(spin)
    var c: Array = Save.data["char_color"]
    preview_model = ModelS.new()
    spin.add_child(preview_model)
    preview_model.build(Color(c[0], c[1], c[2]))
    char_mats = preview_model.shirt_mats

func _mesh(m: Mesh, pos: Vector3, col: Color) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    mi.mesh = m
    mi.position = pos
    var mt := StandardMaterial3D.new()
    mt.albedo_color = col
    mi.material_override = mt
    spin.add_child(mi)
    return mi

func _process(delta: float) -> void:
    if spin:
        spin.rotate_y(delta * 0.8)
    if preview_model:
        preview_model.animate(delta, 0.0)
