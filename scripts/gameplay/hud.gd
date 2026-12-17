extends Control

var game
var hp_bar: ProgressBar
var ar_bar: ProgressBar
var info: Label
var wep: Label
var warn: Label
var hint: Label
var feed_lbl: Label
var compass: Label
var mm: Control
var feed_t := 0.0
var flash_a := 0.0
var hit_a := 0.0
var hit_head := false
var head_a := 0.0
var kill_a := 0.0
var kill_lbl: Label
var big_map := false

func _lbl(preset: int, l: float, t: float, r: float, b: float, size := 16, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
    var x := Label.new()
    x.set_anchors_preset(preset)
    x.offset_left = l
    x.offset_top = t
    x.offset_right = r
    x.offset_bottom = b
    x.horizontal_alignment = align
    x.add_theme_font_size_override("font_size", size)
    x.add_theme_color_override("font_outline_color", Color.BLACK)
    x.add_theme_constant_override("outline_size", 4)
    add_child(x)
    return x

func _bar(t: float, b: float, col: Color) -> ProgressBar:
    var p := ProgressBar.new()
    p.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    p.offset_left = -140
    p.offset_right = 140
    p.offset_top = t
    p.offset_bottom = b
    p.show_percentage = false
    p.max_value = 100
    p.modulate = col
    add_child(p)
    return p

func setup(g) -> void:
    game = g
    set_anchors_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    mm = Control.new()
    mm.set_anchors_preset(Control.PRESET_TOP_LEFT)
    mm.offset_left = 10
    mm.offset_top = 10
    mm.offset_right = 180
    mm.offset_bottom = 180
    mm.mouse_filter = Control.MOUSE_FILTER_IGNORE
    mm.draw.connect(_draw_mm)
    add_child(mm)
    info = _lbl(Control.PRESET_CENTER_TOP, -220, 8, 220, 70, 16, HORIZONTAL_ALIGNMENT_CENTER)
    compass = _lbl(Control.PRESET_CENTER_TOP, -100, 72, 100, 98, 16, HORIZONTAL_ALIGNMENT_CENTER)
    warn = _lbl(Control.PRESET_CENTER, -260, -130, 260, -90, 22, HORIZONTAL_ALIGNMENT_CENTER)
    warn.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
    kill_lbl = _lbl(Control.PRESET_CENTER, -200, 70, 200, 100, 18, HORIZONTAL_ALIGNMENT_CENTER)
    kill_lbl.add_theme_color_override("font_color", Color(1, 0.3, 0.3))
    hint = _lbl(Control.PRESET_CENTER_BOTTOM, -200, -112, 200, -80, 16, HORIZONTAL_ALIGNMENT_CENTER)
    wep = _lbl(Control.PRESET_TOP_RIGHT, -260, 56, -10, 130, 16, HORIZONTAL_ALIGNMENT_RIGHT)
    feed_lbl = _lbl(Control.PRESET_TOP_LEFT, 10, 190, 420, 260, 14)
    hp_bar = _bar(-56, -38, Color(0.3, 1.0, 0.4))
    ar_bar = _bar(-34, -20, Color(0.4, 0.6, 1.0))
    var b := Button.new()
    b.text = "MENU"
    b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    b.offset_left = -90
    b.offset_right = -10
    b.offset_top = 10
    b.offset_bottom = 46
    b.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn"))
    add_child(b)
    var mb := Button.new()
    mb.text = "MAP"
    mb.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    mb.offset_left = -180
    mb.offset_right = -100
    mb.offset_top = 10
    mb.offset_bottom = 46
    mb.pressed.connect(_toggle_map)
    add_child(mb)

func kill_icon(victim_name: String) -> void:
    kill_a = 1.6
    kill_lbl.text = "ELIMINATED  " + victim_name

func hit_marker(head: bool) -> void:
    hit_a = 1.0
    hit_head = head
    if head:
        head_a = 1.0

func _toggle_map() -> void:
    big_map = not big_map
    if big_map:
        mm.set_anchors_preset(Control.PRESET_CENTER)
        mm.offset_left = -230.0
        mm.offset_right = 230.0
        mm.offset_top = -230.0
        mm.offset_bottom = 230.0
    else:
        mm.set_anchors_preset(Control.PRESET_TOP_LEFT)
        mm.offset_left = 10.0
        mm.offset_right = 180.0
        mm.offset_top = 10.0
        mm.offset_bottom = 180.0

func feed(t: String) -> void:
    feed_lbl.text = t
    feed_t = 4.0

func flash_damage() -> void:
    flash_a = 1.0

func show_result(title: String, sub: String) -> void:
    var p := PanelContainer.new()
    p.set_anchors_preset(Control.PRESET_CENTER)
    p.offset_left = -200
    p.offset_right = 200
    p.offset_top = -100
    p.offset_bottom = 100
    var v := VBoxContainer.new()
    var t := Label.new()
    t.text = title
    t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    t.add_theme_font_size_override("font_size", 40)
    var s := Label.new()
    s.text = sub
    s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    var b := Button.new()
    b.text = "Main Menu"
    b.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main_menu/main_menu.tscn"))
    v.add_child(t)
    v.add_child(s)
    v.add_child(b)
    p.add_child(v)
    add_child(p)

func _fmt(sec: float) -> String:
    var s := maxi(0, int(sec))
    return "%d:%02d" % [s / 60, s % 60]

func _process(delta: float) -> void:
    if game == null or game.player == null:
        return
    var vsz := get_viewport_rect().size
    if size != vsz:
        position = Vector2.ZERO
        size = vsz
    var p = game.player
    hp_bar.value = p.hp
    ar_bar.value = p.armor
    var z := "NO ZONE"
    if game.zone_on:
        if game.zone_final:
            z = "FINAL ZONE"
        elif game.zone_state == "wait":
            z = "ZONE SHRINKS IN " + _fmt(game.zone_timer)
        else:
            z = "ZONE SHRINKING " + _fmt(game.zone_timer)
    info.text = "ALIVE %d    KILLS %d\n%s    MATCH %s" % [game.alive_count(), p.kills, z, _fmt(game.match_time)]
    var wid: String = p.weapons[p.cur]
    var w: Dictionary = game.WDB.W[wid]
    var ammo := "-" if int(w["mag"]) == 0 else "%d / %d" % [int(p.mags[wid]), p.reserve]
    var rl := "  RELOADING" if p.reload_left > 0.0 else ""
    wep.text = "%s\n%s%s\nGrenades %d   Walls %d%s" % [w["name"], ammo, rl, p.grenades, p.walls, "   Helmet" if p.helmet else ""]
    var bearing := fposmod(rad_to_deg(-p.yaw), 360.0)
    var dirs := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
    compass.text = "%s  %d" % [dirs[int((bearing + 22.5) / 45.0) % 8], int(bearing)]
    warn.text = "WARNING: OUTSIDE SAFE ZONE" if not game.in_zone(p.global_position, 0.0) and p.alive else ""
    if p.car != null:
        hint.text = "%d km/h    USE: EXIT VEHICLE" % int(absf(p.car.speed) * 3.6)
    elif p.alive and game.nearest_car(p.global_position, 4.5) != null:
        hint.text = "USE: ENTER VEHICLE"
    else:
        hint.text = ""
    if feed_t > 0.0:
        feed_t -= delta
        if feed_t <= 0.0:
            feed_lbl.text = ""
    flash_a = maxf(0.0, flash_a - delta * 2.0)
    hit_a = maxf(0.0, hit_a - delta * 4.0)
    head_a = maxf(0.0, head_a - delta * 1.2)
    kill_a = maxf(0.0, kill_a - delta * 0.8)
    kill_lbl.modulate.a = clampf(kill_a * 1.5, 0.0, 1.0)
    if kill_a <= 0.0:
        kill_lbl.text = ""
    queue_redraw()
    mm.queue_redraw()

func _draw() -> void:
    var c := get_viewport_rect().size / 2.0
    draw_line(c + Vector2(-10, 0), c + Vector2(-4, 0), Color.WHITE, 2.0)
    draw_line(c + Vector2(4, 0), c + Vector2(10, 0), Color.WHITE, 2.0)
    draw_line(c + Vector2(0, -10), c + Vector2(0, -4), Color.WHITE, 2.0)
    draw_line(c + Vector2(0, 4), c + Vector2(0, 10), Color.WHITE, 2.0)
    if hit_a > 0.0:
        var hc := Color(1, 0.2, 0.2, hit_a) if hit_head else Color(1, 1, 1, hit_a)
        for dv in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
            draw_line(c + dv * 6.0, c + dv * 14.0, hc, 2.5)
    if kill_a > 0.0:
        var ka := clampf(kill_a * 1.5, 0.0, 1.0)
        var kp := c + Vector2(0, 38)
        var wc := Color(1, 1, 1, ka)
        var kd := Color(0, 0, 0, ka)
        draw_line(kp + Vector2(-16, 10), kp + Vector2(16, 26), wc, 4.0)
        draw_line(kp + Vector2(16, 10), kp + Vector2(-16, 26), wc, 4.0)
        draw_circle(kp, 14.0, wc)
        draw_rect(Rect2(kp + Vector2(-8, 8), Vector2(16, 10)), wc)
        draw_circle(kp + Vector2(-5, -1), 3.8, kd)
        draw_circle(kp + Vector2(5, -1), 3.8, kd)
        draw_colored_polygon(PackedVector2Array([kp + Vector2(0, 3), kp + Vector2(-2.5, 8), kp + Vector2(2.5, 8)]), kd)
        draw_arc(kp, 24.0, 0, TAU, 28, Color(1, 0.25, 0.25, ka), 2.5)
    if head_a > 0.0:
        var sp := c + Vector2(0, -62)
        var hc2 := Color(1, 0.25, 0.25, minf(1.0, head_a * 2.0))
        var dk := Color(0, 0, 0, minf(1.0, head_a * 2.0))
        draw_circle(sp, 14.0, hc2)
        draw_rect(Rect2(sp + Vector2(-8, 8), Vector2(16, 11)), hc2)
        draw_circle(sp + Vector2(-5, -1), 3.8, dk)
        draw_circle(sp + Vector2(5, -1), 3.8, dk)
        draw_colored_polygon(PackedVector2Array([sp + Vector2(0, 3), sp + Vector2(-2.5, 8), sp + Vector2(2.5, 8)]), dk)
        for tx in [-3.5, 0.0, 3.5]:
            draw_line(sp + Vector2(tx, 12), sp + Vector2(tx, 18), dk, 1.5)
    if flash_a > 0.0:
        draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(1, 0, 0, flash_a * 0.3))

func _draw_mm() -> void:
    var s := mm.size
    var sc: float = s.x / (game.HALF * 2.0)
    var c := s / 2.0
    mm.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.55))
    if game.zone_on:
        mm.draw_arc(c + game.zone_center * sc, game.zone_radius * sc, 0, TAU, 48, Color(0.3, 0.6, 1.0), 2.0)
        if game.zone_state == "shrink":
            mm.draw_arc(c + game.zone_to_c * sc, game.zone_to_r * sc, 0, TAU, 32, Color.WHITE, 1.0)
    for l in game.loot:
        mm.draw_circle(c + Vector2(l.position.x, l.position.z) * sc, 1.2, Color(1, 0.9, 0.2))
    for cv in game.cars:
        if is_instance_valid(cv):
            var cp: Vector2 = c + Vector2(cv.global_position.x, cv.global_position.z) * sc
            mm.draw_rect(Rect2(cp - Vector2(3, 3), Vector2(6, 6)), Color(0.2, 0.8, 1.0))
    for d in game.drops:
        if is_instance_valid(d):
            var dp: Vector2 = c + Vector2(d.position.x, d.position.z) * sc
            mm.draw_rect(Rect2(dp - Vector2(4, 4), Vector2(8, 8)), Color(0.8, 0.3, 1.0))
    for f in game.fighters:
        if f.alive and f != game.player:
            mm.draw_circle(c + Vector2(f.global_position.x, f.global_position.z) * sc, 2.0, Color(1, 0.25, 0.25))
    var pl = game.player
    var pp: Vector2 = c + Vector2(pl.global_position.x, pl.global_position.z) * sc
    mm.draw_circle(pp, 3.5, Color(0.3, 1, 1))
    mm.draw_line(pp, pp + Vector2(-sin(pl.yaw), -cos(pl.yaw)) * 9.0, Color(0.3, 1, 1), 2.0)
