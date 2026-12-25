class_name DiveHUD
extends Control
## Minimalist, warm, rounded AAA-inspired dive HUD ("adult-cute" ocean aesthetic).
## All layout widths are computed dynamically with safe viewport margins so text
## NEVER clips or spills outside visible areas at any window resolution.

signal start_requested()
signal resume_requested()

const C_GLASS := Color(0.03, 0.07, 0.10, 0.62)
const C_GLASS_SOFT := Color(0.04, 0.09, 0.12, 0.44)
const C_BORDER := Color(0.76, 0.92, 0.96, 0.16)
const C_IVORY := Color(0.92, 0.96, 0.98, 0.95)
const C_MUTED := Color(0.62, 0.76, 0.82, 0.82)
const C_CORAL := Color(1.0, 0.48, 0.42, 0.96)
const C_MINT := Color(0.36, 0.94, 0.74, 0.96)
const C_GOLD := Color(0.98, 0.84, 0.40, 0.94)
const C_AMBER := Color(0.98, 0.68, 0.28, 0.96)
const C_CYAN := Color(0.42, 0.88, 0.98, 0.96)

var _playing: bool = false
var _show_help: bool = false
var _seed_value: int = 1337
var _state: Dictionary = {
	"oxygen_pct": 1.0,
	"oxygen_sec": 120.0,
	"pressure_bar": 1.0,
	"in_squeeze": false,
	"silt_level": 0.0,
	"depth": 0.0,
	"elevation": 2.4,
	"max_depth": 0.0,
	"submerged": false,
	"zone": "CENOTE ENTRANCE",
	"heading_deg": 0.0,
	"glowsticks": 40,
	"glow_color_name": "CYAN",
	"glow_color": Color(0.14, 1.0, 0.80),
	"beam_mode": 1,
	"pitons": 0,
	"sonar_ready": true,
	"sonar_hint": false,
	"nearest_beacon": {},
	"mission": {},
	"can_interact": false,
	"interact_label": "",
	"beacons_done": 0,
	"beacons_total": 3,
	"invert_y": true,
}

var _toast_text: String = ""
var _toast_timer: float = 0.0
var _toast_max_dur: float = 3.2
var _toast_color: Color = C_CYAN

var _title_panel: Control
var _hud_layer: Control
var _pause_panel: Control
var _seed_label: Label
var _pause_seed_label: Label
var _font: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_build_title_overlay()
	_build_pause_overlay()

	_hud_layer = Control.new()
	_hud_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.visible = false
	add_child(_hud_layer)
	_hud_layer.draw.connect(_draw_dive_hud)


func set_mode(playing: bool, paused: bool) -> void:
	_playing = playing
	_title_panel.visible = not playing
	_hud_layer.visible = playing and not paused
	_pause_panel.visible = paused
	if playing:
		_hud_layer.queue_redraw()


func set_seed_label(seed_val: int) -> void:
	_seed_value = seed_val
	if _seed_label:
		_seed_label.text = "SEED %d" % seed_val
	if _pause_seed_label:
		_pause_seed_label.text = "Seed %d  •  override with -- --seed=<value>" % seed_val


func update_state(info: Dictionary) -> void:
	_state = info
	if _hud_layer and _hud_layer.visible:
		_hud_layer.queue_redraw()


func show_toast(text: String, color: Color = C_CYAN, duration: float = 3.6) -> void:
	_toast_text = text
	_toast_color = color
	_toast_timer = duration
	_toast_max_dur = maxf(duration, 0.5)
	if _hud_layer:
		_hud_layer.queue_redraw()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _hud_layer and _hud_layer.visible:
			_hud_layer.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_H and _playing:
			_show_help = not _show_help
			_hud_layer.queue_redraw()
		elif not _playing and (event.keycode == KEY_ENTER or event.keycode == KEY_SPACE):
			start_requested.emit()
	if event is InputEventJoypadButton and event.pressed and not _playing:
		if event.button_index == JOY_BUTTON_A or event.button_index == JOY_BUTTON_START:
			start_requested.emit()


func _make_glass_style(bg: Color = C_GLASS, border: Color = C_BORDER, radius: int = 16, pad_x: int = 24, pad_y: int = 18) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


func _build_title_overlay() -> void:
	_title_panel = Control.new()
	_title_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_title_panel)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.01, 0.03, 0.05, 0.34)
	_title_panel.add_child(shade)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 28)
	_title_panel.add_child(margin)

	var outer := VBoxContainer.new()
	outer.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(outer)

	# Top breathing space
	var top_sp := Control.new()
	top_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(top_sp)

	# Centered minimal title stack
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add_theme_stylebox_override("panel", _make_glass_style(Color(0.02, 0.05, 0.08, 0.56), Color(0.68, 0.90, 0.96, 0.14), 22, 40, 32))
	outer.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vbox)

	# Tiny cute minimalist diving-ring emblem
	var emblem := Control.new()
	emblem.custom_minimum_size = Vector2(44, 44)
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	emblem.draw.connect(func():
		var c := emblem.size * 0.5
		emblem.draw_arc(c, 16.0, 0.0, TAU, 32, Color(0.45, 0.92, 1.0, 0.78), 2.0, true)
		emblem.draw_circle(c, 5.2, C_CORAL)
		emblem.draw_circle(c + Vector2(12.0, -11.0), 2.5, Color(0.82, 0.98, 1.0, 0.85))
	)
	vbox.add_child(emblem)

	var pill := Label.new()
	pill.text = "SEARCH  &  RESCUE"
	pill.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill.add_theme_font_size_override("font_size", 11)
	pill.add_theme_color_override("font_color", C_CORAL)
	vbox.add_child(pill)

	var title := Label.new()
	title.text = "CENOTE OBSCURA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", C_IVORY)
	vbox.add_child(title)

	var brief := Label.new()
	brief.text = "Someone is trapped deep beneath the flooded maze.\nFollow the few faint red flares, reach them, and bring them home."
	brief.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brief.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	brief.custom_minimum_size = Vector2(420, 0)
	brief.add_theme_font_size_override("font_size", 13)
	brief.add_theme_color_override("font_color", C_MUTED)
	vbox.add_child(brief)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 8)
	vbox.add_child(sp)

	var btn := Button.new()
	btn.text = "Dive In"
	btn.custom_minimum_size = Vector2(200, 46)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.10, 0.36, 0.44, 0.85), Color(0.55, 0.94, 1.0, 0.65), 23, 28, 10))
	btn.add_theme_stylebox_override("hover", _make_glass_style(Color(0.16, 0.50, 0.58, 0.95), Color(0.75, 0.98, 1.0, 0.95), 23, 28, 10))
	btn.add_theme_stylebox_override("pressed", _make_glass_style(Color(0.08, 0.28, 0.36, 0.95), C_MINT, 23, 28, 10))
	btn.add_theme_color_override("font_color", C_IVORY)
	btn.pressed.connect(func(): start_requested.emit())
	vbox.add_child(btn)

	# Bottom spacing + clean minimal footer bar
	var bot_sp := Control.new()
	bot_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(bot_sp)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 18)
	outer.add_child(footer)

	var hint := Label.new()
	hint.text = "WASD / L-Stick Move  ·  R-Stick / Mouse Look  ·  G / □ Glowstick  ·  F / △ Lamp  ·  V / R3 Sonar  ·  E / ↑ Rescue"
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.74, 0.86, 0.90, 0.72))
	footer.add_child(hint)

	_seed_label = Label.new()
	_seed_label.text = "SEED 1337"
	_seed_label.add_theme_font_size_override("font_size", 11)
	_seed_label.add_theme_color_override("font_color", Color(0.45, 0.86, 0.94, 0.72))
	footer.add_child(_seed_label)


func _build_pause_overlay() -> void:
	_pause_panel = Control.new()
	_pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.visible = false
	add_child(_pause_panel)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.03, 0.05, 0.62)
	_pause_panel.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.add_child(center)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_glass_style(Color(0.03, 0.07, 0.10, 0.84), Color(0.68, 0.90, 0.96, 0.22), 20, 34, 28))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "Paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", C_IVORY)
	vbox.add_child(title)

	_pause_seed_label = Label.new()
	_pause_seed_label.text = "Seed 1337"
	_pause_seed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_seed_label.add_theme_font_size_override("font_size", 11)
	_pause_seed_label.add_theme_color_override("font_color", C_CYAN)
	vbox.add_child(_pause_seed_label)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(grid)

	var rows := [
		["ACTION", "KEYBOARD", "PS5 PAD"],
		["Move / Swim", "W A S D", "Left Stick"],
		["Look (Y-Inv)", "Mouse", "Right Stick"],
		["Ascend / Dive", "Space / C", "L1,✕ / R1,L2,○"],
		["Boost Swim", "Shift", "L3"],
		["Headlamp", "F / R", "△ / →"],
		["Glowstick", "G / Wheel", "□ / ←"],
		["Safety Line", "Q / X", "↓"],
		["Sonar Ping", "V / Tab", "R3"],
		["Rescue / Interact", "E", "↑"],
	]
	for ri in range(rows.size()):
		var row: Array = rows[ri]
		for ci in range(3):
			var l := Label.new()
			l.text = row[ci]
			l.add_theme_font_size_override("font_size", 10 if ri == 0 else 12)
			l.add_theme_color_override("font_color", C_MUTED if (ri == 0 or ci == 0) else C_IVORY)
			grid.add_child(l)

	var note := Label.new()
	note.text = "Press [I] to toggle controller Y-axis invert  •  [H] for mini overlay"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 11)
	note.add_theme_color_override("font_color", C_MUTED)
	vbox.add_child(note)

	var btn := Button.new()
	btn.text = "Resume Dive"
	btn.custom_minimum_size = Vector2(180, 42)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.10, 0.36, 0.44, 0.85), Color(0.55, 0.94, 1.0, 0.58), 21, 22, 8))
	btn.add_theme_stylebox_override("hover", _make_glass_style(Color(0.16, 0.50, 0.58, 0.95), Color(0.75, 0.98, 1.0, 0.92), 21, 22, 8))
	btn.add_theme_color_override("font_color", C_IVORY)
	btn.pressed.connect(func(): resume_requested.emit())
	vbox.add_child(btn)


# === Rounded pill drawing helpers ===

func _pill(rect: Rect2, bg: Color, border: Color = Color(0, 0, 0, 0), radius: float = 12.0) -> void:
	var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(int(r))
	if border.a > 0.005:
		style.border_color = border
		style.set_border_width_all(1)
	_hud_layer.draw_style_box(style, rect)


func _txt_w(text: String, size: int) -> float:
	return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _txt(pos: Vector2, text: String, size: int, col: Color) -> void:
	_hud_layer.draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _draw_dive_hud() -> void:
	var s := _hud_layer.size
	var cx := s.x * 0.5
	var cy := s.y * 0.5
	var margin := 24.0

	# 1. Delicate breathing center dot reticle
	_hud_layer.draw_circle(Vector2(cx, cy), 1.8, Color(0.94, 0.98, 1.0, 0.65))
	_hud_layer.draw_arc(Vector2(cx, cy), 6.0, 0.0, TAU, 24, Color(0.84, 0.96, 1.0, 0.22), 1.0, true)

	# 2. Top-center: soft rounded Location + Compass pill
	var zone_str := (_state["zone"] as String).capitalize()
	var heading := int(round(_state["heading_deg"]))
	var card := _heading_to_cardinal(heading)
	var top_txt := "%s   ·   %03d° %s" % [zone_str, heading, card]
	var top_w := _txt_w(top_txt, 13) + 34.0
	var top_rect := Rect2(cx - top_w * 0.5, margin, top_w, 30.0)
	_pill(top_rect, C_GLASS, C_BORDER, 15.0)
	_txt(Vector2(top_rect.position.x + 17.0, top_rect.position.y + 20.0), top_txt, 13, C_IVORY)

	# 2b. Compact mission pill tucked cleanly below location pill
	var mission: Dictionary = _state.get("mission", {})
	var m_phase: int = mission.get("phase", 0)
	var m_dist: float = mission.get("dist", 0.0)
	var m_dot := C_CORAL
	var m_txt := "Find the missing diver"
	if m_phase == 1:
		m_dot = C_MINT
		m_txt = "Bring them to the surface  ·  %.0fm" % m_dist
	elif m_phase == 2:
		m_dot = C_MINT
		m_txt = "Rescued! Safe at the surface"
	var m_w := _txt_w(m_txt, 11) + 36.0
	var m_rect := Rect2(cx - m_w * 0.5, top_rect.end.y + 6.0, m_w, 22.0)
	_pill(m_rect, C_GLASS_SOFT, Color(m_dot.r, m_dot.g, m_dot.b, 0.30), 11.0)
	var dot_pulse := 0.72 + 0.28 * sin(Time.get_ticks_msec() * 0.005)
	_hud_layer.draw_circle(Vector2(m_rect.position.x + 13.0, m_rect.get_center().y), 3.2, Color(m_dot.r, m_dot.g, m_dot.b, dot_pulse))
	_txt(Vector2(m_rect.position.x + 22.0, m_rect.position.y + 15.0), m_txt, 11, C_IVORY)

	# 3. Bottom-center: Oxygen Dive Pill (wide when submerged, sleek mini pill on land)
	var ox_pct: float = clampf(_state["oxygen_pct"], 0.0, 1.0)
	var ox_sec: float = _state.get("oxygen_sec", ox_pct * DiverPlayer.MAX_OXYGEN)
	var press_bar: float = _state.get("pressure_bar", 1.0)
	var is_sub: bool = _state["submerged"]
	var ox_col := DiverModel.oxygen_color(ox_pct)

	if is_sub:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.011)
		if ox_pct <= 0.18:
			ox_col = ox_col.lerp(Color(1.0, 0.65, 0.65), pulse * 0.55)
		var mw := clampf(s.x * 0.28, 280.0, 360.0)
		var mx := cx - mw * 0.5
		var my := s.y - margin - 52.0
		var border := Color(ox_col.r, ox_col.g, ox_col.b, 0.28 + (0.48 * pulse if ox_pct <= 0.22 else 0.0))
		_pill(Rect2(mx, my, mw, 52.0), C_GLASS, border, 16.0)

		var silt_amt: float = _state.get("silt_level", 0.0)
		var status := "Surface now!" if ox_pct <= 0.16 else ("Low air" if ox_pct <= 0.32 else ("Silt-out" if silt_amt > 0.38 else ("Tight squeeze" if _state.get("in_squeeze", false) else "O2  ·  %.1f bar" % press_bar)))
		var st_col := ox_col if (ox_pct <= 0.32 or _state.get("in_squeeze", false)) else (C_AMBER if silt_amt > 0.38 else C_MUTED)
		_hud_layer.draw_circle(Vector2(mx + 17.0, my + 17.0), 3.4, ox_col)
		_txt(Vector2(mx + 26.0, my + 21.0), status, 11, st_col)

		var mins := int(floor(ox_sec / 60.0))
		var secs := int(floor(fmod(ox_sec, 60.0)))
		var right_txt := "%d:%02d  ·  %d%%" % [mins, secs, int(round(ox_pct * 100.0))]
		var rw := _txt_w(right_txt, 12)
		_txt(Vector2(mx + mw - rw - 16.0, my + 21.0), right_txt, 12, ox_col)

		# Smooth rounded capsule bar with gentle blue -> green -> yellow -> orange -> red gradient
		var bar_x := mx + 16.0
		var bar_y := my + 30.0
		var bar_w := mw - 32.0
		var bar_h := 10.0
		_pill(Rect2(bar_x, bar_y, bar_w, bar_h), Color(1.0, 1.0, 1.0, 0.10), Color(0, 0, 0, 0), 5.0)
		var fill_w := maxf(bar_w * ox_pct, 8.0) if ox_pct > 0.005 else 0.0
		if fill_w > 0.0:
			_pill(Rect2(bar_x, bar_y, fill_w, bar_h), ox_col, Color(0, 0, 0, 0), 5.0)
	else:
		# Calm compact surface O2 pill tucked cleanly bottom-left
		var ow := 156.0
		var oy := s.y - margin - 40.0
		_pill(Rect2(margin, oy, ow, 40.0), C_GLASS, C_BORDER, 14.0)
		var lbl := "Refilling O2" if ox_pct < 0.99 else "O2 full"
		_hud_layer.draw_circle(Vector2(margin + 14.0, oy + 14.0), 3.0, ox_col)
		_txt(Vector2(margin + 23.0, oy + 18.0), lbl, 11, C_IVORY if ox_pct < 0.99 else C_MUTED)
		var pw := _txt_w("%d%%" % int(round(ox_pct * 100.0)), 11)
		_txt(Vector2(margin + ow - pw - 14.0, oy + 18.0), "%d%%" % int(round(ox_pct * 100.0)), 11, ox_col)
		_pill(Rect2(margin + 14.0, oy + 26.0, ow - 28.0, 6.0), Color(1.0, 1.0, 1.0, 0.10), Color(0, 0, 0, 0), 3.0)
		if ox_pct > 0.005:
			_pill(Rect2(margin + 14.0, oy + 26.0, maxf((ow - 28.0) * ox_pct, 6.0), 6.0), ox_col, Color(0, 0, 0, 0), 3.0)

	# 4. Bottom-right: compact dynamic-width Gear Dock (NEVER clips text!)
	var beam_names := ["Off", "Spot", "Flood"]
	var g_items := [
		{"key": "G/□", "label": "%d %s" % [_state["glowsticks"], (_state["glow_color_name"] as String).capitalize()], "col": _state["glow_color"]},
		{"key": "F/R", "label": beam_names[_state["beam_mode"]], "col": C_CYAN if _state["beam_mode"] > 0 else C_MUTED},
		{"key": "Q", "label": "%d line" % _state["pitons"], "col": C_GOLD},
		{"key": "V", "label": "Sonar" if _state["sonar_ready"] else "...", "col": C_MINT if _state["sonar_ready"] else C_MUTED},
	]
	var dock_right := s.x - margin - 72.0 # Clean gap to the left of the Depth-O-Meter!
	var dock_y := s.y - margin - 32.0
	var cur_x := dock_right
	for i in range(g_items.size() - 1, -1, -1):
		var it: Dictionary = g_items[i]
		var full_txt := "%s  %s" % [it["key"], it["label"]]
		var w := _txt_w(full_txt, 11) + 32.0
		var rx := cur_x - w
		_pill(Rect2(rx, dock_y, w, 30.0), C_GLASS, C_BORDER, 15.0)
		_hud_layer.draw_circle(Vector2(rx + 12.0, dock_y + 15.0), 3.0, it["col"])
		_txt(Vector2(rx + 20.0, dock_y + 19.0), it["key"], 10, C_MUTED)
		var kw := _txt_w(it["key"], 10)
		_txt(Vector2(rx + 20.0 + kw + 6.0, dock_y + 19.0), it["label"], 11, C_IVORY)
		cur_x = rx - 6.0

	# 5. Right edge: Sleek Vertical Depth-O-Meter
	var depth: float = _state["depth"]
	var elev: float = _state.get("elevation", -depth)
	_draw_depth_o_meter(s, margin, elev, depth, _state.get("max_depth", 0.0))

	# 6. Top-left tiny controls whisper pill (or clean expanded card on [H])
	if _show_help:
		var lines := [
			"WASD / L-Stick   Move & swim",
			"Mouse / R-Stick  Look (Y-Inv: %s [I])" % ("on" if _state.get("invert_y", true) else "off"),
			"Space / C  ·  L1,✕ / R1,L2,○   Up / Down",
			"F / R  ·  △ / →   Headlamp",
			"G / □  ·  Wheel / ←   Glowstick / Color",
			"Q / X  ·  ↓   Safety line",
			"V / R3   Sonar   ·   E / ↑   Rescue",
		]
		var card_w := 268.0
		var card_h := 24.0 + lines.size() * 17.0
		_pill(Rect2(margin, margin, card_w, card_h), C_GLASS, C_BORDER, 14.0)
		for i in range(lines.size()):
			_txt(Vector2(margin + 14.0, margin + 22.0 + i * 17.0), lines[i], 11, C_IVORY)
	else:
		var h_txt := "H  Controls   ·   Esc  Pause"
		var hw := _txt_w(h_txt, 11) + 26.0
		_pill(Rect2(margin, margin, hw, 26.0), C_GLASS_SOFT, C_BORDER, 13.0)
		_txt(Vector2(margin + 13.0, margin + 17.0), h_txt, 11, C_MUTED)

	# 7. Sonar ping readout pill (cleanly above O2 meter)
	if _state["sonar_hint"] and not mission.is_empty():
		var s_txt := "Missing diver  ·  %.0fm away" % m_dist if m_phase == 0 else "Surface exit  ·  %.0fm away" % m_dist
		var s_col := C_CORAL if m_phase == 0 else C_MINT
		var sw := _txt_w(s_txt, 12) + 34.0
		var sy := s.y - margin - 92.0
		_pill(Rect2(cx - sw * 0.5, sy, sw, 26.0), C_GLASS, Color(s_col.r, s_col.g, s_col.b, 0.45), 13.0)
		_hud_layer.draw_circle(Vector2(cx - sw * 0.5 + 13.0, sy + 13.0), 3.2, s_col)
		_txt(Vector2(cx - sw * 0.5 + 22.0, sy + 17.0), s_txt, 12, C_IVORY)

	# 8. Context Interact Pill below reticle
	if _state["can_interact"]:
		var il: String = _state["interact_label"]
		var iw := _txt_w(il, 13) + 36.0
		var iy := cy + 36.0
		_pill(Rect2(cx - iw * 0.5, iy, iw, 32.0), Color(0.03, 0.14, 0.16, 0.86), Color(0.45, 0.96, 0.84, 0.55), 16.0)
		_txt(Vector2(cx - iw * 0.5 + 18.0, iy + 21.0), il, 13, C_IVORY)

	# 9. Toast notification pill with smooth fade
	if _toast_timer > 0.0 and _toast_text != "":
		var fade_out := clampf(_toast_timer * 1.4, 0.0, 1.0)
		var fade_in := clampf((_toast_max_dur - _toast_timer) * 4.5, 0.0, 1.0)
		var alpha := minf(fade_out, fade_in)
		var tw := _txt_w(_toast_text, 13) + 38.0
		var ty := m_rect.end.y + 12.0
		_pill(Rect2(cx - tw * 0.5, ty, tw, 30.0), Color(0.03, 0.08, 0.11, 0.78 * alpha), Color(_toast_color.r, _toast_color.g, _toast_color.b, 0.45 * alpha), 15.0)
		_txt(Vector2(cx - tw * 0.5 + 19.0, ty + 20.0), _toast_text, 13, Color(C_IVORY.r, C_IVORY.g, C_IVORY.b, alpha))


func _draw_depth_o_meter(s: Vector2, margin: float, elev: float, depth: float, max_depth: float) -> void:
	var panel_w := 52.0
	var px := s.x - margin - panel_w
	var top_y := 96.0
	var bot_y := s.y - margin - 24.0
	var gh := maxf(bot_y - top_y, 160.0)
	var min_e := -36.0
	var max_e := 10.0

	# Rounded vertical glass track
	_pill(Rect2(px, top_y - 24.0, panel_w, gh + 48.0), C_GLASS, C_BORDER, 20.0)
	var lbl_w := _txt_w("DEPTH", 9)
	_txt(Vector2(px + (panel_w - lbl_w) * 0.5, top_y - 8.0), "DEPTH", 9, C_MUTED)

	var track_x := px + panel_w - 16.0
	var track_w := 6.0
	_pill(Rect2(track_x, top_y, track_w, gh), Color(1.0, 1.0, 1.0, 0.08), Color(0, 0, 0, 0), 3.0)

	# Smooth gradient fill along depth track
	var segs := 28
	var seg_h := gh / float(segs)
	for i in range(segs):
		var t := float(i) / float(segs - 1)
		var e := lerpf(max_e, min_e, t)
		var c: Color
		if e >= 0.0:
			c = Color(0.95, 0.82, 0.46, 0.42)
		elif e > -12.0:
			c = Color(0.28, 0.88, 0.94, 0.52).lerp(Color(0.18, 0.56, 0.92, 0.58), -e / 12.0)
		else:
			c = Color(0.18, 0.56, 0.92, 0.58).lerp(Color(0.32, 0.28, 0.84, 0.70), clampf((-e - 12.0) / 24.0, 0.0, 1.0))
		_hud_layer.draw_rect(Rect2(track_x, top_y + i * seg_h, track_w, seg_h + 0.5), c)

	# Crisp scale labels strictly inside panel width
	for e_tick in [10, 0, -10, -20, -30]:
		var t := inverse_lerp(max_e, min_e, float(e_tick))
		var ty := top_y + t * gh
		var col := C_CYAN if e_tick == 0 else Color(0.76, 0.88, 0.92, 0.52)
		_hud_layer.draw_line(Vector2(track_x - 5.0, ty), Vector2(track_x + track_w, ty), col, 1.8 if e_tick == 0 else 1.0)
		var tlbl := "0" if e_tick == 0 else "%d" % e_tick
		var tw := _txt_w(tlbl, 9)
		_txt(Vector2(track_x - tw - 8.0, ty + 3.0), tlbl, 9, col)

	# Subtle max-depth marker inside panel
	if max_depth > 0.5:
		var mt := clampf(inverse_lerp(max_e, min_e, -max_depth), 0.0, 1.0)
		var my := top_y + mt * gh
		_hud_layer.draw_circle(Vector2(track_x + track_w * 0.5, my), 2.8, C_CORAL)
		var max_lbl := "↓%.0fm" % max_depth
		var mlw := _txt_w(max_lbl, 9)
		_txt(Vector2(px + (panel_w - mlw) * 0.5, bot_y + 15.0), max_lbl, 9, C_CORAL)

	# Live sliding indicator dot + crisp floating readout pill to the left (never clipped!)
	var clamped_e := clampf(elev, min_e, max_e)
	var ct := inverse_lerp(max_e, min_e, clamped_e)
	var py := clampf(top_y + ct * gh, top_y + 10.0, bot_y - 10.0)
	var pcol := C_GOLD if elev >= 0.0 else (C_CYAN if depth < 20.0 else Color(0.58, 0.72, 1.0))

	_hud_layer.draw_circle(Vector2(track_x + track_w * 0.5, py), 5.0, pcol)
	_hud_layer.draw_circle(Vector2(track_x + track_w * 0.5, py), 2.0, C_IVORY)

	var badge := ("+%.1fm" % elev) if elev >= 0.0 else ("-%.1fm" % depth)
	var bw := _txt_w(badge, 11) + 18.0
	var b_rect := Rect2(px - bw - 8.0, py - 11.0, bw, 22.0)
	_pill(b_rect, C_GLASS, Color(pcol.r, pcol.g, pcol.b, 0.58), 11.0)
	_txt(Vector2(b_rect.position.x + 9.0, b_rect.position.y + 15.0), badge, 11, pcol)


func _heading_to_cardinal(deg: int) -> String:
	var dirs := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var idx := int(floor((float(deg) + 22.5) / 45.0)) % 8
	return dirs[idx]
