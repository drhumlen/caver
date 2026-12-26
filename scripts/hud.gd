class_name DiveHUD
extends Control
## Flat, editorial, minimalist indie-AAA dive HUD.
## Zero rounded SaaS pills, zero heavy chrome — crisp typography, 1px hairlines,
## subtle shadows, and rock-solid viewport-size anchoring (never clips at (0,0)).

signal start_requested()
signal resume_requested()

const C_IVORY := Color(0.93, 0.96, 0.97, 0.95)
const C_MUTED := Color(0.68, 0.78, 0.82, 0.72)
const C_FAINT := Color(0.84, 0.92, 0.95, 0.24)
const C_SHADOW := Color(0.0, 0.01, 0.02, 0.78)
const C_CORAL := Color(1.0, 0.42, 0.36, 0.96)
const C_MINT := Color(0.36, 0.92, 0.72, 0.96)
const C_GOLD := Color(0.96, 0.82, 0.38, 0.94)
const C_AMBER := Color(0.98, 0.66, 0.24, 0.96)
const C_CYAN := Color(0.46, 0.88, 0.96, 0.94)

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
	"cam_dist": 3.85,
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
var _toast_max_dur: float = 3.6
var _toast_color: Color = C_CYAN

var _title_panel: Control
var _hud_layer: Control
var _pause_panel: Control
var _seed_label: Label
var _pause_seed_label: Label
var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sync_root_rect()
	get_viewport().size_changed.connect(_sync_root_rect)

	_build_title_overlay()
	_build_pause_overlay()

	_hud_layer = Control.new()
	_hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.visible = false
	add_child(_hud_layer)
	_hud_layer.draw.connect(_draw_dive_hud)
	_sync_root_rect()


func _sync_root_rect() -> void:
	anchor_left = 0.0
	anchor_top = 0.0
	anchor_right = 1.0
	anchor_bottom = 1.0
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	for child in [_title_panel, _hud_layer, _pause_panel]:
		if child:
			child.anchor_left = 0.0
			child.anchor_top = 0.0
			child.anchor_right = 1.0
			child.anchor_bottom = 1.0
			child.offset_left = 0.0
			child.offset_top = 0.0
			child.offset_right = 0.0
			child.offset_bottom = 0.0
	if _hud_layer:
		_hud_layer.queue_redraw()


func set_mode(playing: bool, paused: bool) -> void:
	_playing = playing
	_sync_root_rect()
	_title_panel.visible = not playing
	_hud_layer.visible = playing and not paused
	_pause_panel.visible = paused
	if playing:
		_hud_layer.queue_redraw()


func set_seed_label(seed_val: int, theme_name: String = "") -> void:
	_seed_value = seed_val
	var suffix := ("  ·  %s" % theme_name) if theme_name != "" else ""
	if _seed_label:
		_seed_label.text = "SEED %d%s" % [seed_val, suffix]
	if _pause_seed_label:
		_pause_seed_label.text = "SEED %d%s  ·  --seed=<value>" % [seed_val, suffix]


func update_state(info: Dictionary) -> void:
	_state = info
	if _hud_layer and _hud_layer.visible:
		_hud_layer.queue_redraw()


func show_toast(text: String, color: Color = C_CYAN, duration: float = 3.8) -> void:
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


func _flat_btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(0)
	s.content_margin_left = 34
	s.content_margin_right = 34
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s


func _build_title_overlay() -> void:
	_title_panel = Control.new()
	add_child(_title_panel)

	# Subtle cinematic dark top/bottom scrim (no boxy card!)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.0, 0.015, 0.025, 0.28)
	_title_panel.add_child(shade)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 44)
	margin.add_theme_constant_override("margin_bottom", 28)
	_title_panel.add_child(margin)

	var outer := VBoxContainer.new()
	outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_child(outer)

	# Push title gracefully into upper-third so our little diver shines cleanly underneath!
	var top_sp := Control.new()
	top_sp.custom_minimum_size = Vector2(0, 28)
	outer.add_child(top_sp)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	outer.add_child(stack)

	var tag := Label.new()
	tag.text = "SEARCH  &  RESCUE"
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_theme_font_size_override("font_size", 11)
	tag.add_theme_color_override("font_color", C_CORAL)
	tag.add_theme_color_override("font_shadow_color", C_SHADOW)
	tag.add_theme_constant_override("shadow_offset_y", 1)
	stack.add_child(tag)

	var title := Label.new()
	title.text = "C E N O T E   O B S C U R A"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", C_IVORY)
	title.add_theme_color_override("font_shadow_color", C_SHADOW)
	title.add_theme_constant_override("shadow_offset_y", 2)
	stack.add_child(title)

	# Razor-thin 64px horizontal rule
	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(64, 1)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rule.color = Color(0.92, 0.96, 0.98, 0.35)
	stack.add_child(rule)

	var brief := Label.new()
	brief.text = "A diver is trapped deep beneath the flooded maze. Follow the faint red flares and bring them home."
	brief.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brief.add_theme_font_size_override("font_size", 13)
	brief.add_theme_color_override("font_color", Color(0.82, 0.90, 0.93, 0.84))
	brief.add_theme_color_override("font_shadow_color", C_SHADOW)
	brief.add_theme_constant_override("shadow_offset_y", 1)
	stack.add_child(brief)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	stack.add_child(gap)

	var btn := Button.new()
	btn.text = "BEGIN DIVE"
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_stylebox_override("normal", _flat_btn_style(Color(0.02, 0.05, 0.07, 0.55), Color(0.92, 0.96, 0.98, 0.65)))
	btn.add_theme_stylebox_override("hover", _flat_btn_style(Color(0.92, 0.96, 0.98, 0.92), Color(0.92, 0.96, 0.98, 1.0)))
	btn.add_theme_stylebox_override("pressed", _flat_btn_style(Color(0.36, 0.92, 0.72, 0.92), C_MINT))
	btn.add_theme_color_override("font_color", C_IVORY)
	btn.add_theme_color_override("font_hover_color", Color(0.03, 0.06, 0.09))
	btn.pressed.connect(func(): start_requested.emit())
	stack.add_child(btn)

	# Expand spacer pushes footer cleanly to bottom edge
	var mid_sp := Control.new()
	mid_sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(mid_sp)

	var footer := HBoxContainer.new()
	footer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(footer)

	var hint := Label.new()
	hint.text = "WASD / L-Stick  Move    ·    Mouse / R-Stick  Look    ·    G / □  Glowstick    ·    F / △  Lamp    ·    ↑↓ / +-  Camera    ·    V / R3  Sonar"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.76, 0.86, 0.90, 0.68))
	hint.add_theme_color_override("font_shadow_color", C_SHADOW)
	hint.add_theme_constant_override("shadow_offset_y", 1)
	footer.add_child(hint)

	_seed_label = Label.new()
	_seed_label.text = "SEED 1337"
	_seed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_seed_label.add_theme_font_size_override("font_size", 11)
	_seed_label.add_theme_color_override("font_color", Color(0.58, 0.84, 0.92, 0.68))
	_seed_label.add_theme_color_override("font_shadow_color", C_SHADOW)
	_seed_label.add_theme_constant_override("shadow_offset_y", 1)
	footer.add_child(_seed_label)


func _build_pause_overlay() -> void:
	_pause_panel = Control.new()
	_pause_panel.visible = false
	add_child(_pause_panel)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.025, 0.04, 0.78)
	_pause_panel.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	center.add_child(vbox)

	var title := Label.new()
	title.text = "P A U S E D"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", C_IVORY)
	vbox.add_child(title)

	_pause_seed_label = Label.new()
	_pause_seed_label.text = "SEED 1337"
	_pause_seed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_seed_label.add_theme_font_size_override("font_size", 11)
	_pause_seed_label.add_theme_color_override("font_color", C_MUTED)
	vbox.add_child(_pause_seed_label)

	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(360, 1)
	rule.color = C_FAINT
	vbox.add_child(rule)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 36)
	grid.add_theme_constant_override("v_separation", 7)
	vbox.add_child(grid)

	var rows := [
		["ACTION", "KEYBOARD", "PS5 PAD"],
		["Move / Swim", "W A S D", "Left Stick"],
		["Look (Y-Inv)", "Mouse", "Right Stick"],
		["Ascend / Dive", "Space / C", "L1, R2, ✕ / R1, L2, ○"],
		["Boost Swim", "Shift", "L3"],
		["Headlamp", "F / R", "△ / →"],
		["Glowstick", "G / Wheel", "□ / ←"],
		["Camera Dist.", "- / +", "↑ / ↓"],
		["Sonar Ping", "V / Tab", "R3"],
		["Rescue / Interact", "E (or swim close)", "Touchpad / Share / Close"],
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
	note.text = "[I] Toggle controller Y-axis invert    ·    [H] Mini controls"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 11)
	note.add_theme_color_override("font_color", C_MUTED)
	vbox.add_child(note)

	var btn := Button.new()
	btn.text = "RESUME"
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_stylebox_override("normal", _flat_btn_style(Color(0, 0, 0, 0.25), Color(0.92, 0.96, 0.98, 0.65)))
	btn.add_theme_stylebox_override("hover", _flat_btn_style(Color(0.92, 0.96, 0.98, 0.92), Color(0.92, 0.96, 0.98, 1.0)))
	btn.add_theme_color_override("font_color", C_IVORY)
	btn.add_theme_color_override("font_hover_color", Color(0.03, 0.06, 0.09))
	btn.pressed.connect(func(): resume_requested.emit())
	vbox.add_child(btn)


# === Crisp flat typographic drawing helpers ===

func _w(text: String, size: int) -> float:
	return _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _t(pos: Vector2, text: String, size: int, col: Color) -> void:
	# Subtle 1px drop shadow keeps flat text razor-legible with zero bulky background boxes!
	_hud_layer.draw_string(_font, pos + Vector2(0.0, 1.2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.0, 0.0, 0.0, 0.72 * col.a))
	_hud_layer.draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _draw_dive_hud() -> void:
	var s := get_viewport_rect().size
	if s.x < 10.0 or s.y < 10.0:
		return
	var cx := s.x * 0.5
	var cy := s.y * 0.5
	var pad := 32.0

	# 1. Whisper-thin center reticle dot
	_hud_layer.draw_circle(Vector2(cx, cy), 1.6, Color(0.95, 0.98, 1.0, 0.55))

	# 2. Top-Center: clean flat zone title + compass + thin hairline + mission subtitle
	var zone_str: String = _state["zone"]
	var heading := int(round(_state["heading_deg"]))
	var card := _heading_to_cardinal(heading)
	var top_txt := "%s   ·   %03d° %s" % [zone_str, heading, card]
	var top_w := _w(top_txt, 12)
	_t(Vector2(cx - top_w * 0.5, pad + 10.0), top_txt, 12, C_IVORY)

	var line_half := maxf(top_w * 0.5 + 10.0, 96.0)
	_hud_layer.draw_line(Vector2(cx - line_half, pad + 18.0), Vector2(cx + line_half, pad + 18.0), C_FAINT, 1.0)

	var mission: Dictionary = _state.get("mission", {})
	var m_phase: int = mission.get("phase", 0)
	var m_dist: float = mission.get("dist", 0.0)
	var m_col := C_CORAL
	var m_txt := "FIND MISSING DIVER"
	if m_phase == 1:
		m_col = C_MINT
		m_txt = "RETURN OUTSIDE  ·  %.0fM" % m_dist
	elif m_phase == 2:
		m_col = C_MINT
		m_txt = "RESCUE COMPLETE"
	var mw_txt := _w(m_txt, 10)
	var dot_p := 0.65 + 0.35 * sin(Time.get_ticks_msec() * 0.005)
	_hud_layer.draw_circle(Vector2(cx - mw_txt * 0.5 - 10.0, pad + 30.0), 2.5, Color(m_col.r, m_col.g, m_col.b, dot_p))
	_t(Vector2(cx - mw_txt * 0.5, pad + 34.0), m_txt, 10, m_col)

	# 3. Top-Left: tiny flat hint (or crisp frameless controls list on [H])
	if _show_help:
		var lines := [
			"WASD / L-STICK    Move & swim",
			"MOUSE / R-STICK   Look (Y-Inv: %s [I])" % ("ON" if _state.get("invert_y", true) else "OFF"),
			"SPACE / C         Ascend / Dive",
			"R2,✕ / L2         Ascend / Dive (Pad)",
			"F / △ · ← / →     Lamp On/Off · 0-5",
			"○                 Quick Red Lamp",
			"G / □             Drop glowstick",
			"WHL / C · L1/R1   Glowstick color",
			"+ / - · ↑ / ↓     Zoom (to 1st-person)",
			"V / R3            Sonar ping",
			"E / Swim close    Rescue / Interact",
		]
		_hud_layer.draw_rect(Rect2(pad - 10.0, pad - 6.0, 296.0, lines.size() * 17.0 + 18.0), Color(0.01, 0.025, 0.04, 0.72))
		_hud_layer.draw_line(Vector2(pad - 10.0, pad - 6.0), Vector2(pad - 10.0, pad + lines.size() * 17.0 + 12.0), C_FAINT, 1.0)
		for i in range(lines.size()):
			_t(Vector2(pad + 2.0, pad + 12.0 + i * 17.0), lines[i], 10, C_IVORY)
	else:
		_t(Vector2(pad, pad + 10.0), "H  CONTROLS    ·    ESC  PAUSE", 10, C_MUTED)

	# 3b. Top-Right: tiny unobtrusive FPS counter + active seed ID
	var tr_txt := "%d FPS  ·  SEED %d" % [Engine.get_frames_per_second(), _seed_value]
	var tr_w := _w(tr_txt, 10)
	_t(Vector2(s.x - pad - tr_w, pad + 10.0), tr_txt, 10, Color(C_MUTED.r, C_MUTED.g, C_MUTED.b, 0.65))

	# 4. Bottom-Center (submerged) / Bottom-Left (dry): razor-clean flat O2 dive gauge
	var ox_pct: float = clampf(_state["oxygen_pct"], 0.0, 1.0)
	var ox_sec: float = _state.get("oxygen_sec", ox_pct * DiverPlayer.MAX_OXYGEN)
	var press_bar: float = _state.get("pressure_bar", 1.0)
	var is_sub: bool = _state["submerged"]
	var ox_col := DiverModel.oxygen_color(ox_pct)

	var lvl: int = _state.get("lamp_level", 3)
	var bat: float = clampf(_state.get("headlamp_energy", 1.0), 0.0, 1.0)
	var lamp_on_st: bool = _state.get("lamp_on", true) and bat > 0.0
	var lvl_tags := ["OFF", "L1 RED", "L2 DIM", "L3 MED", "L4 HIGH", "L5 FLOOD"]
	var drain_marks := ["", "·", "·", "›", "››", "›››"]
	var lamp_col := (Color(1.0, 0.28, 0.22) if lvl == 1 else (C_AMBER if bat < 0.25 else C_CYAN)) if lamp_on_st else (C_CORAL if bat <= 0.0 else C_MUTED)

	if is_sub:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.011)
		if ox_pct <= 0.18:
			ox_col = ox_col.lerp(Color(1.0, 0.6, 0.6), pulse * 0.55)
		var bar_w := clampf(s.x * 0.27, 260.0, 340.0)
		var bx := cx - bar_w * 0.5
		var by := s.y - pad - 28.0

		var silt_amt: float = _state.get("silt_level", 0.0)
		var left_lbl := "SURFACE NOW" if ox_pct <= 0.16 else ("LOW OXYGEN" if ox_pct <= 0.32 else ("SILT-OUT" if silt_amt > 0.38 else ("TIGHT SQUEEZE" if _state.get("in_squeeze", false) else "O2  ·  %.1f BAR" % press_bar)))
		var left_col := ox_col if (ox_pct <= 0.32 or _state.get("in_squeeze", false)) else (C_AMBER if silt_amt > 0.38 else C_MUTED)
		_t(Vector2(bx, by - 9.0), left_lbl, 10, left_col)

		var mins := int(floor(ox_sec / 60.0))
		var secs := int(floor(fmod(ox_sec, 60.0)))
		var right_lbl := "%d:%02d  ·  %d%%" % [mins, secs, int(round(ox_pct * 100.0))]
		var rw := _w(right_lbl, 11)
		_t(Vector2(bx + bar_w - rw, by - 9.0), right_lbl, 11, ox_col)

		# Flat 24-segment diving pressure bar (no bubble chrome!)
		var segs := 24
		var gap := 2.0
		var sw := (bar_w - gap * float(segs - 1)) / float(segs)
		for i in range(segs):
			var filled := float(i) / float(segs) < ox_pct
			var sc := ox_col if filled else Color(1.0, 1.0, 1.0, 0.11)
			_hud_layer.draw_rect(Rect2(bx + float(i) * (sw + gap), by, sw, 5.0), sc)

		# Headlamp Energy bar directly below O2 so burn rate is immediately visible!
		var ey := by + 13.0
		var e_bar_col := lamp_col
		if lamp_on_st and bat <= 0.18:
			e_bar_col = e_bar_col.lerp(Color(1.0, 0.6, 0.6), pulse * 0.55)
		_hud_layer.draw_rect(Rect2(bx, ey, bar_w, 4.0), Color(1.0, 1.0, 1.0, 0.11))
		_hud_layer.draw_rect(Rect2(bx, ey, bar_w * bat, 4.0), e_bar_col)
		var e_left := ("PWR  ·  %s  %s" % [lvl_tags[lvl], drain_marks[lvl]]) if lamp_on_st else ("PWR  ·  NO POWER" if bat <= 0.0 else "PWR  ·  OFF")
		var e_right := "%d%%" % int(round(bat * 100.0))
		_t(Vector2(bx, ey + 14.0), e_left, 9, Color(e_bar_col.r, e_bar_col.g, e_bar_col.b, 0.85))
		_t(Vector2(bx + bar_w - _w(e_right, 9), ey + 14.0), e_right, 9, Color(e_bar_col.r, e_bar_col.g, e_bar_col.b, 0.90))
	else:
		var bx := pad
		var by := s.y - pad - 28.0
		var bw := 136.0
		var lbl := "REFILLING O2" if ox_pct < 0.99 else "O2"
		_t(Vector2(bx, by - 9.0), lbl, 10, C_IVORY if ox_pct < 0.99 else C_MUTED)
		var pct_lbl := "%d%%" % int(round(ox_pct * 100.0))
		_t(Vector2(bx + bw - _w(pct_lbl, 10), by - 9.0), pct_lbl, 10, ox_col)
		_hud_layer.draw_rect(Rect2(bx, by, bw, 3.0), Color(1.0, 1.0, 1.0, 0.12))
		_hud_layer.draw_rect(Rect2(bx, by, bw * ox_pct, 3.0), ox_col)

		# Dry headlamp battery / charging bar directly below O2!
		var ey := by + 18.0
		var p_lbl := "RECHARGING" if bat < 0.99 else ("PWR · %s" % lvl_tags[lvl] if lamp_on_st else "PWR · OFF")
		_t(Vector2(bx, ey - 8.0), p_lbl, 9, C_IVORY if bat < 0.99 else Color(lamp_col.r, lamp_col.g, lamp_col.b, 0.82))
		var b_pct_lbl := "%d%%" % int(round(bat * 100.0))
		_t(Vector2(bx + bw - _w(b_pct_lbl, 9), ey - 8.0), b_pct_lbl, 9, lamp_col)
		_hud_layer.draw_rect(Rect2(bx, ey, bw, 3.0), Color(1.0, 1.0, 1.0, 0.12))
		_hud_layer.draw_rect(Rect2(bx, ey, bw * bat, 3.0), lamp_col)

	# 5. Bottom-Center: modern minimalist 4-slot glowstick hotbar (Minecraft-inspired, dive-HUD styled!)
	var g_idx: int = int(_state.get("glow_color_idx", 1))
	var g_counts_raw = _state.get("glow_counts", [3, 8, 14, 28])
	var slot_sz := 44.0
	var slot_gap := 7.0
	var total_hb_w := slot_sz * 4.0 + slot_gap * 3.0
	var hb_x := cx - total_hb_w * 0.5
	var hb_y := (s.y - pad - 58.0 - slot_sz) if is_sub else (s.y - pad - slot_sz)
	var active_name: String = _state.get("glow_color_name", "CYAN")
	var active_col: Color = _state.get("glow_color", C_CYAN)
	var name_txt := "%s  ·  L1 / R1" % active_name
	_t(Vector2(cx - _w(name_txt, 9) * 0.5, hb_y - 6.0), name_txt, 9, Color(active_col.r, active_col.g, active_col.b, 0.85))
	for si in range(4):
		var cfg: Dictionary = DiverPlayer.GLOW_TYPES[si]
		var scol: Color = cfg["col"]
		var scnt: int = int(g_counts_raw[si]) if si < g_counts_raw.size() else 0
		var stag: String = cfg["tag"]
		var sel := si == g_idx
		var empty := scnt <= 0
		var rx := hb_x + float(si) * (slot_sz + slot_gap)
		var rect := Rect2(rx, hb_y, slot_sz, slot_sz)
		# Dark flat glass square
		var bg_a := 0.34 if empty else (0.82 if sel else 0.62)
		_hud_layer.draw_rect(rect, Color(0.015, 0.035, 0.052, bg_a))
		if sel and not empty:
			_hud_layer.draw_rect(rect, Color(scol.r, scol.g, scol.b, 0.10))
			_hud_layer.draw_rect(Rect2(rx, hb_y, slot_sz, 2.0), Color(scol.r, scol.g, scol.b, 0.95))
		var b_col := (Color(scol.r, scol.g, scol.b, 0.92) if sel else Color(1.0, 1.0, 1.0, 0.16)) if not empty else Color(1.0, 1.0, 1.0, 0.07)
		_hud_layer.draw_rect(rect, b_col, false, 1.5 if sel else 1.0)
		# Diagonal vector glowstick icon scaled proportionally to its actual physical size!
		var icon_lens := [23.0, 18.0, 14.0, 9.5]
		var icon_ws := [5.4, 4.2, 3.3, 2.5]
		var icon_len: float = float(icon_lens[si])
		var icon_w: float = float(icon_ws[si])
		var ic := Vector2(rx + slot_sz * 0.5, hb_y + slot_sz * 0.46)
		var dvec := Vector2(0.76, -0.65)
		var p_a: Vector2 = ic - dvec * (icon_len * 0.5)
		var p_b: Vector2 = ic + dvec * (icon_len * 0.5)
		var ia := 0.18 if empty else (1.0 if sel else 0.72)
		# Subtle soft halo behind luminous Blue/Cyan sticks
		if si <= 1 and not empty:
			_hud_layer.draw_line(p_a, p_b, Color(scol.r, scol.g, scol.b, 0.24 if si == 0 else 0.14), icon_w + 5.0, true)
		_hud_layer.draw_line(p_a, p_b, Color(scol.r, scol.g, scol.b, ia), icon_w, true)
		if si == 0 and not empty:
			# Crisp icy-white core shimmer for the Blue XL super flare
			_hud_layer.draw_line(p_a, p_b, Color(0.95, 0.98, 1.0, 0.78), icon_w * 0.40, true)
		# Tiny dark end-caps
		_hud_layer.draw_circle(p_a, icon_w * 0.48, Color(0.08, 0.10, 0.12, ia))
		_hud_layer.draw_circle(p_b, icon_w * 0.48, Color(0.08, 0.10, 0.12, ia))
		# Diagonal out-of-stock hairline slash
		if empty:
			_hud_layer.draw_line(Vector2(rx + 8.0, hb_y + slot_sz - 8.0), Vector2(rx + slot_sz - 8.0, hb_y + 8.0), Color(0.9, 0.35, 0.32, 0.38), 1.0)
		# Size tag top-left & count badge bottom-right
		_t(Vector2(rx + 4.0, hb_y + 10.0), stag, 8, Color(C_MUTED.r, C_MUTED.g, C_MUTED.b, 0.28 if empty else (0.85 if sel else 0.56)))
		var cnt_s := str(scnt)
		var cw := _w(cnt_s, 10)
		_t(Vector2(rx + slot_sz - cw - 4.0, hb_y + slot_sz - 4.0), cnt_s, 10, Color(0.9, 0.36, 0.34, 0.55) if empty else (C_IVORY if sel else Color(C_IVORY.r, C_IVORY.g, C_IVORY.b, 0.74)))

	# 6. Bottom-Right: tiny, delicate right-aligned action legend + headlamp battery meter
	var lamp_lbl := ("%s · %d%%" % [lvl_tags[lvl], int(round(bat * 100.0))]) if lamp_on_st else ("NO POWER" if bat <= 0.0 else "OFF · %d%%" % int(round(bat * 100.0)))
	var cam_val := "1ST PERSON" if _state.get("is_fp", false) else ("%.1fM" % _state.get("cam_dist", 3.85))
	var micro_rows := [
		{"col": active_col, "val": "DROP FLARE", "key": "G · □"},
		{"col": lamp_col, "val": lamp_lbl, "key": "←→ · F/△"},
		{"col": Color(1.0, 0.28, 0.22), "val": "RED MODE", "key": "○"},
		{"col": C_MINT if _state["sonar_ready"] else C_MUTED, "val": "SONAR" if _state["sonar_ready"] else "···", "key": "V · R3"},
		{"col": C_MUTED, "val": cam_val, "key": "+/- · ↑↓"},
	]
	var right_edge := s.x - pad - 18.0
	var key_col_w := 64.0
	var val_right_x := right_edge - key_col_w - 8.0
	var row_h := 14.0
	var start_y := s.y - pad - float(micro_rows.size() - 1) * row_h - 2.0
	# Razor-thin 2px battery bar neatly above the micro-HUD legend
	var bat_w := 144.0
	var bat_x := right_edge - bat_w
	var bat_y := start_y - 16.0
	_hud_layer.draw_rect(Rect2(bat_x, bat_y, bat_w, 2.0), Color(1.0, 1.0, 1.0, 0.14))
	_hud_layer.draw_rect(Rect2(bat_x, bat_y, bat_w * bat, 2.0), lamp_col)
	for i in range(micro_rows.size()):
		var r: Dictionary = micro_rows[i]
		var ry := start_y + float(i) * row_h
		var vw := _w(r["val"], 9)
		_t(Vector2(right_edge - key_col_w, ry), r["key"], 9, Color(C_MUTED.r, C_MUTED.g, C_MUTED.b, 0.56))
		_t(Vector2(val_right_x - vw, ry), r["val"], 9, Color(C_IVORY.r, C_IVORY.g, C_IVORY.b, 0.80))
		_hud_layer.draw_rect(Rect2(val_right_x - vw - 7.5, ry - 5.2, 3.5, 3.5), Color(r["col"].r, r["col"].g, r["col"].b, 0.85))

	# 6. Right Edge: ultra-clean 1px hairline Depth-O-Meter
	var depth: float = _state["depth"]
	var elev: float = _state.get("elevation", -depth)
	_draw_depth_o_meter(s, pad, elev, depth, _state.get("max_depth", 0.0))

	# 7. Sonar ping distance readout (flat line above glowstick hotbar)
	if _state["sonar_hint"] and not mission.is_empty():
		var s_txt := "SONAR  ·  MISSING DIVER  %.0fM" % m_dist if m_phase == 0 else "SONAR  ·  OUTSIDE EXIT  %.0fM" % m_dist
		var s_col := C_CORAL if m_phase == 0 else C_MINT
		var sw := _w(s_txt, 11)
		_t(Vector2(cx - sw * 0.5, hb_y - 26.0), s_txt, 11, s_col)

	# 8. Interact prompt (minimal dark-backed flat callout cleanly above reticle area)
	if _state["can_interact"]:
		var il: String = _state["interact_label"]
		var iw := _w(il, 12)
		var iy := cy - 68.0
		_hud_layer.draw_rect(Rect2(cx - iw * 0.5 - 12.0, iy - 14.0, iw + 24.0, 22.0), Color(0.01, 0.025, 0.04, 0.72))
		_hud_layer.draw_line(Vector2(cx - iw * 0.5 - 12.0, iy + 8.0), Vector2(cx + iw * 0.5 + 12.0, iy + 8.0), Color(0.28, 0.96, 0.88, 0.65), 1.2)
		_t(Vector2(cx - iw * 0.5, iy + 1.0), il, 12, C_IVORY)

	# 9. Toast notification (flat typography fading cleanly below mission line)
	if _toast_timer > 0.0 and _toast_text != "":
		var fade_out := clampf(_toast_timer * 1.4, 0.0, 1.0)
		var fade_in := clampf((_toast_max_dur - _toast_timer) * 4.0, 0.0, 1.0)
		var alpha := minf(fade_out, fade_in)
		var tw := _w(_toast_text, 12)
		_t(Vector2(cx - tw * 0.5, pad + 62.0), _toast_text, 12, Color(_toast_color.r, _toast_color.g, _toast_color.b, alpha))


func _draw_depth_o_meter(s: Vector2, pad: float, elev: float, depth: float, max_depth: float) -> void:
	var track_x := s.x - pad - 4.0
	var top_y := 112.0
	var bot_y := s.y - pad - 48.0
	var gh := maxf(bot_y - top_y, 160.0)
	var min_e := -100.0 if max_depth > 55.0 else -65.0
	var max_e := 16.0

	# Single razor-thin vertical 1px hairline spine
	_hud_layer.draw_line(Vector2(track_x, top_y), Vector2(track_x, bot_y), C_FAINT, 1.5)

	# Precompute live depth Y so nearby static tick labels yield cleanly (never overlap!)
	var clamped_e := clampf(elev, min_e, max_e)
	var ct := inverse_lerp(max_e, min_e, clamped_e)
	var py := top_y + ct * gh

	# Crisp horizontal tick marks every 5m/10m, labels at clean intervals
	var step := 10 if max_depth > 55.0 else 5
	var tick := 10 if max_depth > 55.0 else 15
	while tick >= int(min_e):
		var t := inverse_lerp(max_e, min_e, float(tick))
		var ty := top_y + t * gh
		var major := (tick % 20 == 0 or tick == 0) if max_depth > 55.0 else (tick % 10 == 0 or tick == 15)
		var w := 10.0 if major else 5.0
		var col := C_CYAN if tick == 0 else (C_MUTED if major else C_FAINT)
		_hud_layer.draw_line(Vector2(track_x - w, ty), Vector2(track_x, ty), col, 1.5 if tick == 0 else 1.0)
		if major and absf(ty - py) > 15.0:
			var lbl := "0" if tick == 0 else "%d" % tick
			_t(Vector2(track_x - w - _w(lbl, 9) - 5.0, ty + 3.0), lbl, 9, col)
		tick -= step

	# Tiny max-depth coral tick
	if max_depth > 0.5:
		var mt := clampf(inverse_lerp(max_e, min_e, -max_depth), 0.0, 1.0)
		var my := top_y + mt * gh
		_hud_layer.draw_line(Vector2(track_x - 8.0, my), Vector2(track_x + 4.0, my), C_CORAL, 1.5)

	# Clean live depth chevron & flat numeric readout
	var pcol := C_GOLD if elev >= 0.0 else (C_CYAN if depth < 20.0 else Color(0.62, 0.76, 1.0))

	_hud_layer.draw_line(Vector2(track_x - 16.0, py), Vector2(track_x + 3.0, py), pcol, 2.0)
	var readout := ("+%.1f M" % elev) if elev >= 0.0 else ("-%.1f M" % depth)
	_t(Vector2(track_x - _w(readout, 11) - 22.0, py + 4.0), readout, 11, pcol)

	# Quiet depth label at top of spine
	var d_lbl := "M"
	_t(Vector2(track_x - _w(d_lbl, 9) * 0.5 - 1.0, top_y - 10.0), d_lbl, 9, C_MUTED)


func _heading_to_cardinal(deg: int) -> String:
	var dirs := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var idx := int(floor((float(deg) + 22.5) / 45.0)) % 8
	return dirs[idx]
