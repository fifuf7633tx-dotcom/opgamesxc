extends Control
# Multi-touch controls: floating joystick (left), look area (right), action buttons.

const JOY_R := 90.0
var move_vec := Vector2.ZERO
var look_accum := Vector2.ZERO
var buttons := {}
var _held := {}
var _tapped := {}
var _touch_action := {}
var joy_finger := -1
var joy_center := Vector2.ZERO
var joy_pos := Vector2.ZERO
var look_finger := -1
var vs := Vector2(1280, 720)

func _ready() -> void:
    set_anchors_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    get_viewport().size_changed.connect(_layout)
    _layout()

func _layout() -> void:
    vs = get_viewport_rect().size
    var w := vs.x
    var h := vs.y
    buttons = {
        "fire": {"p": Vector2(w - 130, h - 190), "r": 58.0, "t": "FIRE"},
        "jump": {"p": Vector2(w - 70, h - 70), "r": 40.0, "t": "JUMP"},
        "aim": {"p": Vector2(w - 230, h - 110), "r": 42.0, "t": "AIM"},
        "reload": {"p": Vector2(w - 330, h - 70), "r": 34.0, "t": "RELOAD"},
        "sprint": {"p": Vector2(w - 60, h - 300), "r": 34.0, "t": "RUN"},
        "crouch": {"p": Vector2(w - 210, h - 250), "r": 34.0, "t": "CROUCH"},
        "switch": {"p": Vector2(w - 300, h - 180), "r": 32.0, "t": "SWAP"},
        "scope": {"p": Vector2(w - 330, h - 290), "r": 30.0, "t": "SCOPE"},
        "grenade": {"p": Vector2(w - 410, h - 190), "r": 32.0, "t": "GRENADE"},
        "wall": {"p": Vector2(w - 420, h - 100), "r": 30.0, "t": "WALL"},
        "use": {"p": Vector2(w - 500, h - 190), "r": 30.0, "t": "USE"},
    }
    queue_redraw()

func take(a: String) -> bool:
    if _tapped.has(a):
        _tapped.erase(a)
        return true
    return false

func is_held(a: String) -> bool:
    return _held.has(a)

func consume_look() -> Vector2:
    var v := look_accum
    look_accum = Vector2.ZERO
    return v

func _input(e: InputEvent) -> void:
    if e is InputEventScreenTouch:
        if e.pressed:
            _down(e.index, e.position)
        else:
            _up(e.index)
    elif e is InputEventScreenDrag:
        _drag(e.index, e.position, e.relative)

func _down(idx: int, pos: Vector2) -> void:
    for a in buttons:
        var b: Dictionary = buttons[a]
        if pos.distance_to(b["p"]) <= float(b["r"]) * 1.2:
            _touch_action[idx] = a
            _held[a] = true
            _tapped[a] = true
            queue_redraw()
            return
    if pos.x < vs.x * 0.4 and pos.y > vs.y * 0.25 and joy_finger == -1:
        joy_finger = idx
        joy_center = pos
        joy_pos = pos
    elif look_finger == -1:
        look_finger = idx
    queue_redraw()

func _up(idx: int) -> void:
    if _touch_action.has(idx):
        _held.erase(_touch_action[idx])
        _touch_action.erase(idx)
    elif idx == joy_finger:
        joy_finger = -1
        move_vec = Vector2.ZERO
    elif idx == look_finger:
        look_finger = -1
    queue_redraw()

func _drag(idx: int, pos: Vector2, rel: Vector2) -> void:
    if idx == joy_finger:
        joy_pos = pos
        move_vec = ((pos - joy_center) / JOY_R).limit_length(1.0)
        queue_redraw()
    elif idx == look_finger:
        look_accum += rel
    elif _touch_action.get(idx, "") == "fire":
        look_accum += rel

func _draw() -> void:
    if get_viewport_rect().size != vs:
        _layout()
    for a in buttons:
        var b: Dictionary = buttons[a]
        var p: Vector2 = b["p"]
        var r: float = b["r"]
        var on := _held.has(a)
        draw_circle(p, r, Color(1, 1, 1, 0.28 if on else 0.12))
        draw_arc(p, r, 0, TAU, 32, Color(1, 1, 1, 0.6), 2.0)
        _icon(a, p, r, Color(1, 1, 1, 1.0 if on else 0.9))
    var base := joy_center if joy_finger != -1 else Vector2(130, vs.y - 130)
    draw_circle(base, JOY_R, Color(1, 1, 1, 0.10))
    draw_arc(base, JOY_R, 0, TAU, 40, Color(1, 1, 1, 0.5), 2.0)
    var knob := base + (joy_pos - joy_center).limit_length(JOY_R) if joy_finger != -1 else base
    draw_circle(knob, 34.0, Color(1, 1, 1, 0.35))

func _head(tip: Vector2, dir: Vector2, sz: float, col: Color) -> void:
    var n := Vector2(-dir.y, dir.x)
    var base := tip - dir * sz
    draw_colored_polygon(PackedVector2Array([tip, base + n * sz * 0.6, base - n * sz * 0.6]), col)

func _icon(a: String, p: Vector2, r: float, col: Color) -> void:
    var w := maxf(2.0, r * 0.07)
    match a:
        "fire":
            var bw := r * 0.2
            draw_rect(Rect2(p + Vector2(-bw, -r * 0.05), Vector2(bw * 2, r * 0.45)), col)
            draw_colored_polygon(PackedVector2Array([p + Vector2(-bw, -r * 0.05), p + Vector2(bw, -r * 0.05), p + Vector2(0, -r * 0.4)]), col)
            draw_line(p + Vector2(-bw, r * 0.5), p + Vector2(bw, r * 0.5), col, w)
            draw_line(p + Vector2(-r * 0.4, -r * 0.2), p + Vector2(-r * 0.3, -r * 0.1), col, w)
            draw_line(p + Vector2(r * 0.4, -r * 0.2), p + Vector2(r * 0.3, -r * 0.1), col, w)
        "aim":
            draw_arc(p, r * 0.36, 0, TAU, 28, col, w)
            draw_circle(p, r * 0.07, col)
            for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
                draw_line(p + d * r * 0.5, p + d * r * 0.2, col, w)
        "jump":
            draw_line(p + Vector2(0, r * 0.4), p + Vector2(0, -r * 0.2), col, w * 1.5)
            _head(p + Vector2(0, -r * 0.5), Vector2.UP, r * 0.35, col)
            draw_line(p + Vector2(-r * 0.3, r * 0.5), p + Vector2(r * 0.3, r * 0.5), col, w)
        "crouch":
            draw_line(p + Vector2(0, -r * 0.4), p + Vector2(0, r * 0.2), col, w * 1.5)
            _head(p + Vector2(0, r * 0.5), Vector2.DOWN, r * 0.35, col)
            draw_line(p + Vector2(-r * 0.3, -r * 0.5), p + Vector2(r * 0.3, -r * 0.5), col, w)
        "reload":
            var a1 := deg_to_rad(250.0)
            draw_arc(p, r * 0.38, deg_to_rad(-50.0), a1, 24, col, w * 1.4)
            var e := p + Vector2(cos(a1), sin(a1)) * r * 0.38
            _head(e + Vector2(-sin(a1), cos(a1)) * r * 0.18, Vector2(-sin(a1), cos(a1)), r * 0.3, col)
        "sprint":
            var k := r * 0.5
            draw_colored_polygon(PackedVector2Array([
                p + Vector2(0.15, -0.9) * k, p + Vector2(-0.5, 0.1) * k, p + Vector2(-0.05, 0.1) * k,
                p + Vector2(-0.2, 0.9) * k, p + Vector2(0.5, -0.2) * k, p + Vector2(0.05, -0.2) * k]), col)
        "switch":
            draw_line(p + Vector2(-r * 0.4, -r * 0.2), p + Vector2(r * 0.15, -r * 0.2), col, w)
            _head(p + Vector2(r * 0.45, -r * 0.2), Vector2.RIGHT, r * 0.3, col)
            draw_line(p + Vector2(r * 0.4, r * 0.2), p + Vector2(-r * 0.15, r * 0.2), col, w)
            _head(p + Vector2(-r * 0.45, r * 0.2), Vector2.LEFT, r * 0.3, col)
        "use":
            draw_rect(Rect2(p + Vector2(-r * 0.5, -r * 0.05), Vector2(r, r * 0.3)), col)
            draw_colored_polygon(PackedVector2Array([p + Vector2(-r * 0.3, -r * 0.05), p + Vector2(-r * 0.15, -r * 0.35), p + Vector2(r * 0.2, -r * 0.35), p + Vector2(r * 0.35, -r * 0.05)]), col)
            for wx in [-0.28, 0.28]:
                draw_circle(p + Vector2(r * wx, r * 0.3), r * 0.13, Color(0, 0, 0, 0.9))
                draw_arc(p + Vector2(r * wx, r * 0.3), r * 0.13, 0, TAU, 14, col, w * 0.8)
        "wall":
            draw_rect(Rect2(p + Vector2(-r * 0.42, -r * 0.4), Vector2(r * 0.84, r * 0.8)), col, false, w)
            draw_line(p + Vector2(-r * 0.42, r * 0.1), p + Vector2(-r * 0.05, -r * 0.4), col, w * 0.8)
            draw_line(p + Vector2(-r * 0.1, r * 0.4), p + Vector2(r * 0.42, -r * 0.15), col, w * 0.8)
        "grenade":
            draw_circle(p + Vector2(0, r * 0.12), r * 0.3, col)
            draw_rect(Rect2(p + Vector2(-r * 0.1, -r * 0.3), Vector2(r * 0.2, r * 0.14)), col)
            draw_line(p + Vector2(r * 0.1, -r * 0.26), p + Vector2(r * 0.38, -r * 0.1), col, w)
            draw_arc(p + Vector2(-r * 0.18, -r * 0.3), r * 0.12, 0, TAU, 12, col, w * 0.8)
        "scope":
            draw_arc(p, r * 0.42, 0, TAU, 28, col, w)
            draw_arc(p, r * 0.18, 0, TAU, 20, col, w * 0.8)
            for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
                draw_line(p + d * r * 0.55, p + d * r * 0.28, col, w)
