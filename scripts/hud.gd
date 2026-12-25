class_name DiveHUD
extends Control
## Sleek minimalist dive-computer HUD + live title overlay & pause/help card.

signal start_requested()
signal resume_requested()

var _playing: bool = false
var _show_help: bool = false
var _state: Dictionary = {
	"oxygen_pct": 1.0,
	"depth": 0.0,
	"elevation": 2.4,
	"max_depth": 0.0,
	"submerged": false,
	"zone": "CENOTE ENTRANCE",
	"heading_deg": 0.0,
	"glowsticks": 24,
	"glow_color_name": "CYAN",
	"glow_color": Color(0.14, 1.0, 0.80),
	"beam_mode": 1,
	"pitons": 0,
	"sonar_ready": true,
	"sonar_hint": false,
	"nearest_beacon": {},
	"can_interact": false,
	"interact_label": "",
	"beacons_done": 0,
	"beacons_total": 3,
}

var _toast_text: String = ""
var _toast_timer: float = 0.0
var _toast_color: Color = Color(0.55, 0.96, 1.0)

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
	_hud_layer.visible = playing
	_pause_panel.visible = paused
	if playing:
		_hud_layer.queue_redraw()


func set_seed_label(seed_val: int) -> void:
	if _seed_label:
		_seed_label.text = "SEED %d   •   OVERRIDE WITH  -- --seed=<NUM | WORD | random>" % seed_val
	if _pause_seed_label:
		_pause_seed_label.text = "SEED %d" % seed_val


func update_state(info: Dictionary) -> void:
	_state = info
	if _hud_layer and _hud_layer.visible:
		_hud_layer.queue_redraw()


func show_toast(text: String, color: Color = Color(0.45, 0.96, 1.0), duration: float = 3.2) -> void:
	_toast_text = text
	_toast_color = color
	_toast_timer = duration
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


func _build_title_overlay() -> void:
	_title_panel = Control.new()
	_title_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_title_panel)

	var grad_bg := ColorRect.new()
	grad_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	grad_bg.color = Color(0.01, 0.04, 0.06, 0.36)
	_title_panel.add_child(grad_bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.offset_left = -310
	vbox.offset_right = 310
	vbox.offset_top = -150
	vbox.offset_bottom = 175
	vbox.add_theme_constant_override("separation", 14)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_panel.add_child(vbox)

	var title := Label.new()
	title.text = "CENOTE OBSCURA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", Color(0.86, 0.98, 1.0))
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.08, 0.12, 0.8))
	title.add_theme_constant_override("shadow_offset_y", 3)
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = "SEARCH & RESCUE  •  DEEP SUBTERRANEAN DIVE"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(1.0, 0.42, 0.34, 0.95))
	vbox.add_child(sub)

	var brief := Label.new()
	brief.text = "A diver is trapped deep in the flooded cave maze. Follow the few faint red flares\nthrough pitch-black tunnels and water, reach them, and escort them back to the surface."
	brief.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brief.add_theme_font_size_override("font_size", 12)
	brief.add_theme_color_override("font_color", Color(0.76, 0.88, 0.92, 0.82))
	vbox.add_child(brief)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 18)
	vbox.add_child(spacer)

	var btn := Button.new()
	btn.text = "   BEGIN DIVE   "
	btn.custom_minimum_size = Vector2(240, 48)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", 17)
	var style_n := StyleBoxFlat.new()
	style_n.bg_color = Color(0.06, 0.34, 0.42, 0.82)
	style_n.border_color = Color(0.42, 0.94, 1.0, 0.9)
	style_n.set_border_width_all(2)
	style_n.set_corner_radius_all(6)
	var style_h := style_n.duplicate() as StyleBoxFlat
	style_h.bg_color = Color(0.10, 0.50, 0.60, 0.95)
	btn.add_theme_stylebox_override("normal", style_n)
	btn.add_theme_stylebox_override("hover", style_h)
	btn.add_theme_stylebox_override("pressed", style_h)
	btn.add_theme_color_override("font_color", Color(0.92, 1.0, 1.0))
	btn.pressed.connect(func(): start_requested.emit())
	vbox.add_child(btn)

	var controls := Label.new()
	controls.text = "KB+MOUSE:  WASD Move/Swim  •  SPACE/C Up/Down  •  SHIFT Boost  •  F/R Lamp  •  G Glowstick  •  Q/X Line  •  V Sonar  •  E Beacon\nPS5 / PAD:  L-Stick Move  •  R-Stick Look (Y-Inverted)  •  L1/L2/R1/R2/✕/○ Depth  •  △/→ Lamp  •  □ Glowstick  •  ← Color  •  ↓ Line  •  R3 Sonar  •  ↑ Beacon"
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.add_theme_font_size_override("font_size", 11)
	controls.add_theme_color_override("font_color", Color(0.76, 0.90, 0.94, 0.84))
	vbox.add_child(controls)

	_seed_label = Label.new()
	_seed_label.text = "SEED 1337"
	_seed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seed_label.add_theme_font_size_override("font_size", 11)
	_seed_label.add_theme_color_override("font_color", Color(0.45, 0.82, 0.92, 0.68))
	vbox.add_child(_seed_label)


func _build_pause_overlay() -> void:
	_pause_panel = Control.new()
	_pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_panel.visible = false
	add_child(_pause_panel)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.04, 0.06, 0.62)
	_pause_panel.add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.offset_left = -220
	vbox.offset_right = 220
	vbox.offset_top = -120
	vbox.offset_bottom = 120
	vbox.add_theme_constant_override("separation", 12)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_pause_panel.add_child(vbox)

	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(0.84, 0.97, 1.0))
	vbox.add_child(title)

	_pause_seed_label = Label.new()
	_pause_seed_label.text = "SEED 1337"
	_pause_seed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_seed_label.add_theme_font_size_override("font_size", 11)
	_pause_seed_label.add_theme_color_override("font_color", Color(0.45, 0.86, 0.94, 0.72))
	vbox.add_child(_pause_seed_label)

	var help := Label.new()
	help.text = "KB: WASD • SPACE/C • SHIFT • F/R Lamp • G Glowstick • Q/X Line • V Sonar • E Beacon\nPS5: L-Stick • R-Stick (Y-Inv) • L1/R1/L2/R2/✕/○ Depth • L3 Boost\n△ Headlamp • → Mode • □ Glowstick • ← Color • ↓ Piton • R3 Sonar • ↑ Beacon\n[I] Toggle Controller Y-Invert  •  [H] Mini-Controls"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size", 12)
	help.add_theme_color_override("font_color", Color(0.75, 0.92, 0.96, 0.9))
	vbox.add_child(help)

	var btn := Button.new()
	btn.text = "  RESUME  "
	btn.custom_minimum_size = Vector2(180, 42)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(func(): resume_requested.emit())
	vbox.add_child(btn)


func _draw_dive_hud() -> void:
	var s := _hud_layer.size
	var cx := s.x * 0.5
	var cy := s.y * 0.5

	var accent := Color(0.32, 0.94, 1.0, 0.88)
	var dim := Color(0.72, 0.88, 0.94, 0.62)

	# 1. Delicate center reticle
	_hud_layer.draw_arc(Vector2(cx, cy), 4.5, 0.0, TAU, 16, Color(0.88, 0.98, 1.0, 0.35), 1.3, true)
	_hud_layer.draw_circle(Vector2(cx, cy), 1.4, Color(0.95, 1.0, 1.0, 0.72))

	# 2. Top-center Zone + Compass Heading + Beacons progress
	var zone_str: String = _state["zone"]
	var heading := int(round(_state["heading_deg"]))
	var card := _heading_to_cardinal(heading)
	var top_line := "%s   •   %03d° %s" % [zone_str, heading, card]
	var tw := _font.get_string_size(top_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_hud_layer.draw_rect(Rect2(cx - tw * 0.5 - 16, 18, tw + 32, 30), Color(0.01, 0.05, 0.08, 0.42))
	_hud_layer.draw_line(Vector2(cx - tw * 0.5 - 16, 48), Vector2(cx + tw * 0.5 + 16, 48), Color(0.32, 0.92, 1.0, 0.45), 1.5)
	_hud_layer.draw_string(_font, Vector2(cx - tw * 0.5, 38), top_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.88, 0.98, 1.0, 0.92))

	# Search & Rescue objective readout directly under zone bar
	var mission: Dictionary = _state.get("mission", {})
	var m_phase: int = mission.get("phase", 0)
	var m_dist: float = mission.get("dist", 0.0)
	var m_label := "MISSION: FIND MISSING DIVER  •  FOLLOW RED FLARES"
	var m_col := Color(1.0, 0.42, 0.34, 0.92)
	if m_phase == 1:
		m_label = "ESCORT SURVIVOR TO CENOTE SURFACE  •  %.0fm" % m_dist
		m_col = Color(0.28, 1.0, 0.68, 0.96)
	elif m_phase == 2:
		m_label = "RESCUE COMPLETE  •  SURVIVOR SAFE"
		m_col = Color(0.45, 1.0, 0.80, 0.96)
	var mlw := _font.get_string_size(m_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	_hud_layer.draw_string(_font, Vector2(cx - mlw * 0.5, 68), m_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, m_col)

	# 3. Oxygen Meter — dramatic wide center-bottom diving gauge when submerged
	#    Colors shift Blue -> Green -> Yellow -> Orange -> Red as O2 depletes!
	var ox_pct: float = _state["oxygen_pct"]
	var ox_sec: float = _state.get("oxygen_sec", ox_pct * DiverPlayer.MAX_OXYGEN)
	var press_bar: float = _state.get("pressure_bar", 1.0)
	var is_sub: bool = _state["submerged"]
	var ox_col := DiverModel.oxygen_color(ox_pct)

	if is_sub:
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.011)
		if ox_pct <= 0.18:
			ox_col = ox_col.lerp(Color(1.0, 0.65, 0.65), pulse * 0.55)
		var mw := 360.0
		var mx := cx - mw * 0.5
		var my := s.y - 78.0
		_hud_layer.draw_rect(Rect2(mx, my, mw, 52), Color(0.01, 0.03, 0.05, 0.72))
		_hud_layer.draw_rect(Rect2(mx, my, mw, 52), Color(ox_col.r, ox_col.g, ox_col.b, 0.38 + (0.48 * pulse if ox_pct <= 0.22 else 0.0)), false, 1.4)

		var mins := int(floor(ox_sec / 60.0))
		var secs := int(floor(fmod(ox_sec, 60.0)))
		var time_str := "%02d:%02d" % [mins, secs]
		var silt_amt: float = _state.get("silt_level", 0.0)
		var status_str := "CRITICAL — SURFACE NOW" if ox_pct <= 0.16 else ("LOW OXYGEN" if ox_pct <= 0.32 else ("SILT-OUT • VISIBILITY LOW" if silt_amt > 0.38 else ("TIGHT SQUEEZE" if _state.get("in_squeeze", false) else "O2  •  %.1f BAR" % press_bar)))
		_hud_layer.draw_string(_font, Vector2(mx + 14, my + 19), status_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ox_col if (ox_pct <= 0.32 or _state.get("in_squeeze", false)) else (Color(0.88, 0.72, 0.42, 0.94) if silt_amt > 0.38 else dim))
		var pct_str := "%s  •  %d%%" % [time_str, int(round(ox_pct * 100.0))]
		var pw := _font.get_string_size(pct_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		_hud_layer.draw_string(_font, Vector2(mx + mw - pw - 14, my + 19), pct_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ox_col)

		# Segmented diving pressure bar (24 ticks smoothly showing exact Blue->Green->Yellow->Orange->Red ramp!)
		var segs := 24
		var bar_w := mw - 28.0
		var seg_gap := 3.0
		var seg_w := (bar_w - seg_gap * float(segs - 1)) / float(segs)
		for i in range(segs):
			var seg_t := float(i + 1) / float(segs)
			var filled := float(i) / float(segs) < ox_pct
			var sc := ox_col.lerp(DiverModel.oxygen_color(seg_t), 0.32) if filled else Color(1.0, 1.0, 1.0, 0.08)
			_hud_layer.draw_rect(Rect2(mx + 14 + float(i) * (seg_w + seg_gap), my + 29, seg_w, 12), sc)
	else:
		var bx := 28.0
		var by := s.y - 68.0
		_hud_layer.draw_rect(Rect2(bx, by, 210, 44), Color(0.01, 0.05, 0.08, 0.48))
		_hud_layer.draw_string(_font, Vector2(bx + 12, by + 18), "O2 TANK", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, dim)
		var pct_str := "%d%%" % int(round(ox_pct * 100.0))
		_hud_layer.draw_string(_font, Vector2(bx + 158, by + 18), pct_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ox_col)
		_hud_layer.draw_rect(Rect2(bx + 12, by + 26, 186, 8), Color(1.0, 1.0, 1.0, 0.12))
		_hud_layer.draw_rect(Rect2(bx + 12, by + 26, 186 * clampf(ox_pct, 0.0, 1.0), 8), ox_col)
		if ox_pct < 0.99:
			_hud_layer.draw_string(_font, Vector2(bx + 12, by - 8), "BREATHING AIR • REFILLING O2", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.45, 1.0, 0.82, 0.92))

	# 4. Bottom-right: Equipment telemetry
	var rx := s.x - 296.0
	var ry := s.y - 92.0
	_hud_layer.draw_rect(Rect2(rx, ry, 212, 68), Color(0.01, 0.05, 0.08, 0.48))
	var depth: float = _state["depth"]
	var elev: float = _state.get("elevation", -depth)
	var depth_str := "-%.1f m" % depth if _state["submerged"] else "+%.1f m" % maxf(elev, 0.0)
	var depth_col := accent if _state["submerged"] else Color(0.86, 0.98, 0.82, 0.92)
	_hud_layer.draw_string(_font, Vector2(rx + 12, ry + 20), "DEPTH-O-METER", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, dim)
	_hud_layer.draw_string(_font, Vector2(rx + 128, ry + 21), depth_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, depth_col)

	var beam_names := ["OFF", "SPOT", "FLOOD"]
	var beam_str := "[F/R] %s" % beam_names[_state["beam_mode"]]
	var glow_str := "[G/□] %d %s" % [_state["glowsticks"], _state["glow_color_name"]]
	var line_str := "[Q] %d LINE" % _state["pitons"]
	var sonar_str := "[V] %s" % ("READY" if _state["sonar_ready"] else "PING")
	_hud_layer.draw_string(_font, Vector2(rx + 12, ry + 41), beam_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, dim)
	_hud_layer.draw_string(_font, Vector2(rx + 114, ry + 41), sonar_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, accent if _state["sonar_ready"] else dim)
	_hud_layer.draw_string(_font, Vector2(rx + 12, ry + 58), glow_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, _state["glow_color"])
	_hud_layer.draw_string(_font, Vector2(rx + 114, ry + 58), line_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.88, 0.35, 0.9))

	# 4b. Dedicated Vertical Depth-O-Meter Gauge along right side!
	_draw_depth_o_meter(s, elev, depth, _state.get("max_depth", 0.0))

	# 5. Sonar distance ping readout (shows distance to Missing Diver or Surface!)
	if _state["sonar_hint"] and not mission.is_empty():
		var s_msg := "SONAR PING: MISSING DIVER  •  %.0fm DEEP" % m_dist if m_phase == 0 else "SONAR PING: CENOTE SURFACE  •  %.0fm" % m_dist
		var s_col := Color(1.0, 0.42, 0.34, 0.95) if m_phase == 0 else Color(0.28, 1.0, 0.72, 0.95)
		var mw := _font.get_string_size(s_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		_hud_layer.draw_string(_font, Vector2(cx - mw * 0.5, s.y - 116), s_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, s_col)

	# 6. Interact prompt when near beacon
	if _state["can_interact"]:
		var il: String = _state["interact_label"]
		var iw := _font.get_string_size(il, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		_hud_layer.draw_rect(Rect2(cx - iw * 0.5 - 14, cy + 36, iw + 28, 28), Color(0.02, 0.14, 0.18, 0.72))
		_hud_layer.draw_string(_font, Vector2(cx - iw * 0.5, cy + 56), il, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.55, 1.0, 0.90))

	# 7. Toast notification
	if _toast_timer > 0.0 and _toast_text != "":
		var alpha := clampf(_toast_timer * 1.4, 0.0, 1.0)
		var tc := Color(_toast_color.r, _toast_color.g, _toast_color.b, alpha)
		var ttw := _font.get_string_size(_toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		_hud_layer.draw_string(_font, Vector2(cx - ttw * 0.5, 112), _toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, tc)

	# 8. Optional mini-controls hint (H)
	if _show_help:
		_hud_layer.draw_rect(Rect2(28, 28, 320, 152), Color(0.01, 0.05, 0.08, 0.68))
		var inv_str := "ON" if _state.get("invert_y", true) else "OFF"
		var lines := [
			"WASD / L-Stick   Move & 6DOF Swim",
			"R-Stick / Mouse  Look  (Pad Y-Inv: %s [I])" % inv_str,
			"SPACE/C • L1/R1/L2/R2/✕/○   Up / Down",
			"SHIFT / L3   Fast Swim / Sprint",
			"F/R • △/→   Headlamp Toggle / Mode",
			"G/Wheel • □/←   Glowstick / Color",
			"Q/X • ↓   Safety Piton / Undo",
			"V/TAB • R3   Sonar  •  E/↑   Beacon",
		]
		for i in range(lines.size()):
			_hud_layer.draw_string(_font, Vector2(40, 48 + i * 16), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.84, 0.95, 0.98, 0.92))
	else:
		_hud_layer.draw_string(_font, Vector2(28, 34), "[H] CONTROLS  •  [ESC/OPT] PAUSE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.75, 0.90, 0.95, 0.45))


func _draw_depth_o_meter(s: Vector2, elev: float, depth: float, max_depth: float) -> void:
	var gx := s.x - 46.0
	var top_y := 118.0
	var bot_y := s.y - 118.0
	var gh := maxf(bot_y - top_y, 180.0)
	var min_e := -36.0
	var max_e := 10.0

	# Glass housing strip
	_hud_layer.draw_rect(Rect2(gx - 22.0, top_y - 22.0, 56.0, gh + 44.0), Color(0.01, 0.05, 0.08, 0.44))
	_hud_layer.draw_string(_font, Vector2(gx - 18.0, top_y - 8.0), "DEPTH", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.70, 0.88, 0.94, 0.65))

	# Colored elevation/depth gradient bar
	var segs := 28
	var seg_h := gh / float(segs)
	for i in range(segs):
		var t := float(i) / float(segs - 1)
		var e := lerpf(max_e, min_e, t)
		var c: Color
		if e >= 0.0:
			c = Color(0.88, 0.78, 0.46, 0.45) # Dry cave air
		elif e > -12.0:
			c = Color(0.18, 0.88, 0.92, 0.55).lerp(Color(0.10, 0.52, 0.88, 0.60), -e / 12.0)
		else:
			c = Color(0.10, 0.52, 0.88, 0.60).lerp(Color(0.22, 0.24, 0.78, 0.72), clampf((-e - 12.0) / 24.0, 0.0, 1.0))
		_hud_layer.draw_rect(Rect2(gx + 10.0, top_y + i * seg_h, 6.0, seg_h + 0.5), c)

	# Tick marks & numeric scale every 5m
	var e_tick := int(max_e)
	while e_tick >= int(min_e):
		var t := inverse_lerp(max_e, min_e, float(e_tick))
		var ty := top_y + t * gh
		var major := (e_tick % 10 == 0)
		var tick_w := 10.0 if major else 5.0
		var col := Color(0.45, 0.98, 1.0, 0.92) if e_tick == 0 else Color(0.78, 0.90, 0.95, 0.55 if major else 0.30)
		_hud_layer.draw_line(Vector2(gx + 10.0 - tick_w, ty), Vector2(gx + 16.0, ty), col, 2.0 if e_tick == 0 else 1.0)
		if major:
			var lbl := "0m" if e_tick == 0 else ("%+d" % e_tick)
			_hud_layer.draw_string(_font, Vector2(gx - 20.0, ty + 3.5), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, col)
		e_tick -= 5

	# Subtle max-depth-reached hairline
	if max_depth > 0.5:
		var mt := clampf(inverse_lerp(max_e, min_e, -max_depth), 0.0, 1.0)
		var my := top_y + mt * gh
		_hud_layer.draw_line(Vector2(gx + 6.0, my), Vector2(gx + 22.0, my), Color(1.0, 0.45, 0.36, 0.85), 1.8)
		_hud_layer.draw_string(_font, Vector2(gx - 18.0, bot_y + 16.0), "MAX -%.0f" % max_depth, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(1.0, 0.62, 0.50, 0.80))

	# Live sliding current-depth pointer + readout badge
	var clamped_e := clampf(elev, min_e, max_e)
	var ct := inverse_lerp(max_e, min_e, clamped_e)
	var py := top_y + ct * gh
	var pcol := Color(0.95, 0.86, 0.50) if elev >= 0.0 else (Color(0.32, 0.98, 1.0) if depth < 20.0 else Color(0.55, 0.72, 1.0))
	var tri := PackedVector2Array([
		Vector2(gx + 16.0, py),
		Vector2(gx + 27.0, py - 5.5),
		Vector2(gx + 27.0, py + 5.5),
	])
	_hud_layer.draw_colored_polygon(tri, pcol)
	_hud_layer.draw_line(Vector2(gx + 4.0, py), Vector2(gx + 16.0, py), pcol, 2.0)

	# Floating pill readout to the left of the gauge track
	var badge := ("+%.1f" % elev) if elev >= 0.0 else ("-%.1f" % depth)
	var bw := _font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	_hud_layer.draw_rect(Rect2(gx - bw - 34.0, py - 10.0, bw + 12.0, 19.0), Color(0.01, 0.07, 0.11, 0.82))
	_hud_layer.draw_rect(Rect2(gx - bw - 34.0, py - 10.0, bw + 12.0, 19.0), pcol, false, 1.2)
	_hud_layer.draw_string(_font, Vector2(gx - bw - 28.0, py + 3.5), badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, pcol)


func _heading_to_cardinal(deg: int) -> String:
	var dirs := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var idx := int(floor((float(deg) + 22.5) / 45.0)) % 8
	return dirs[idx]
