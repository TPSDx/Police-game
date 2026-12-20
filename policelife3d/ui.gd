extends Control
# Мобильный интерфейс: плавающий джойстик (слева), свайп справа — камера, кнопка действия,
# стеклянный HUD с иконками, миникарта, компьютер участка и экран проверки телефона.

var g
var joy = Vector2.ZERO
var look = Vector2.ZERO
var jid = -1
var lid = -1
var jc = Vector2.ZERO
var hudp: PanelContainer
var lbl_rank: Label
var lbl_cash: Label
var lbl_rep: Label
var repbar: ProgressBar
var lbl_mis: Label
var lbl_time: Label
var timebox: HBoxContainer
var act: Button
var actic
var jb: Button
var mini
var panel: PanelContainer
var box: VBoxContainer
var tl: Label
var tcount = 0
var cur = null
var audio: AudioStreamPlayer
const TABS = ["Задания", "Карта", "Граждане", "Проверки", "Архив", "Ориентировки", "Штрафы", "Статистика"]
const ACC = Color("38bdf8")

# ---------- иконки (рисуются кодом) ----------
class Ico extends Control:
	var kind = ""
	var col = Color("dbeafe")
	var s = 1.0
	func P(x: float, y: float) -> Vector2:
		return Vector2(x, y) * s
	func _draw() -> void:
		s = minf(size.x, size.y)
		match kind:
			"shield":
				draw_colored_polygon(PackedVector2Array([P(0.5, 0.04), P(0.9, 0.18), P(0.84, 0.62), P(0.5, 0.96), P(0.16, 0.62), P(0.1, 0.18)]), col)
				draw_colored_polygon(PackedVector2Array([P(0.5, 0.2), P(0.74, 0.3), P(0.7, 0.58), P(0.5, 0.8), P(0.3, 0.58), P(0.26, 0.3)]), Color(0.05, 0.1, 0.22))
				draw_circle(P(0.5, 0.48), s * 0.1, col)
			"coin":
				draw_circle(P(0.5, 0.5), s * 0.42, Color("fbbf24"))
				draw_arc(P(0.5, 0.5), s * 0.3, 0, TAU, 24, Color("b45309"), s * 0.06)
				draw_line(P(0.5, 0.32), P(0.5, 0.68), Color("b45309"), s * 0.07)
			"clock":
				draw_arc(P(0.5, 0.5), s * 0.4, 0, TAU, 28, col, s * 0.08)
				draw_line(P(0.5, 0.5), P(0.5, 0.25), col, s * 0.07)
				draw_line(P(0.5, 0.5), P(0.68, 0.58), col, s * 0.07)
			"car":
				draw_colored_polygon(PackedVector2Array([P(0.05, 0.64), P(0.12, 0.44), P(0.3, 0.42), P(0.4, 0.26), P(0.7, 0.26), P(0.82, 0.42), P(0.95, 0.47), P(0.95, 0.66)]), col)
				draw_circle(P(0.28, 0.68), s * 0.1, Color(0.05, 0.1, 0.22))
				draw_circle(P(0.74, 0.68), s * 0.1, Color(0.05, 0.1, 0.22))
			"phone":
				draw_rect(Rect2(P(0.3, 0.08), Vector2(0.4, 0.84) * s), col, false, s * 0.07)
				draw_circle(P(0.5, 0.8), s * 0.045, col)
				draw_line(P(0.42, 0.18), P(0.58, 0.18), col, s * 0.04)
			"pc":
				draw_rect(Rect2(P(0.08, 0.16), Vector2(0.84, 0.52) * s), col, false, s * 0.07)
				draw_line(P(0.5, 0.68), P(0.5, 0.84), col, s * 0.07)
				draw_line(P(0.3, 0.86), P(0.7, 0.86), col, s * 0.07)
			"door":
				draw_rect(Rect2(P(0.2, 0.1), Vector2(0.4, 0.8) * s), col, false, s * 0.07)
				draw_line(P(0.45, 0.5), P(0.92, 0.5), col, s * 0.07)
				draw_line(P(0.78, 0.36), P(0.92, 0.5), col, s * 0.07)
				draw_line(P(0.78, 0.64), P(0.92, 0.5), col, s * 0.07)
			"brief":
				draw_rect(Rect2(P(0.2, 0.12), Vector2(0.6, 0.78) * s), col, false, s * 0.07)
				draw_line(P(0.32, 0.4), P(0.68, 0.4), col, s * 0.06)
				draw_line(P(0.32, 0.56), P(0.68, 0.56), col, s * 0.06)
				draw_line(P(0.32, 0.72), P(0.56, 0.72), col, s * 0.06)

func icon(kind: String, sz: float) -> Control:
	var i = Ico.new()
	i.kind = kind
	i.custom_minimum_size = Vector2(sz, sz)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i

# ---------- миникарта ----------
class MiniMap extends Control:
	var g
	func _draw() -> void:
		var sc = 1.6
		var p = g.player_pos()
		var o = size / 2.0 - Vector2(p.x, p.z) * sc
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.09, 0.15))
		for k in [-75, -25, 25, 75]:
			draw_rect(Rect2(Vector2(k - 7, -120) * sc + o, Vector2(14, 240) * sc), Color(0.17, 0.2, 0.26))
			draw_rect(Rect2(Vector2(-120, k - 7) * sc + o, Vector2(240, 14) * sc), Color(0.17, 0.2, 0.26))
		for i in 9:
			var c = g.bc(i)
			var col = Color(0.12, 0.2, 0.35) if i == 7 else Color(0.1, 0.3, 0.16) if i == 2 else Color(0.28, 0.3, 0.36)
			draw_rect(Rect2(Vector2(c.x - 18, c.z - 18) * sc + o, Vector2(36, 36) * sc), col)
		draw_circle(Vector2(0, 50) * sc + o, 7.0, Color("38bdf8"))
		if g.active != null:
			var z = g.bc(g.active.m.b)
			draw_circle(Vector2(z.x, z.z) * sc + o, 22 * sc, Color(0.22, 0.74, 0.97, 0.28))
			draw_arc(Vector2(z.x, z.z) * sc + o, 22 * sc, 0, TAU, 40, Color("38bdf8"), 2.0)
		var h = g.heading()
		var c0 = size / 2.0
		var f = Vector2(-sin(h), -cos(h))
		var rt = Vector2(-f.y, f.x)
		draw_colored_polygon(PackedVector2Array([c0 + f * 13, c0 - f * 8 + rt * 8, c0 - f * 4, c0 - f * 8 - rt * 8]), Color("4ade80"))

class MapV extends Control:
	var g
	func _draw() -> void:
		var s = minf(size.x, size.y) / 150.0
		for i in 9:
			var c = g.bc(i)
			var r = Rect2(Vector2(c.x + 75 - 18, c.z + 75 - 18) * s, Vector2(36, 36) * s)
			draw_rect(r, Color("1d4ed8") if i == 7 else Color("14243d"))
			draw_rect(r, Color("38bdf8"), false, 2.0)
		if g.active != null:
			var z = g.bc(g.active.m.b)
			draw_circle(Vector2(z.x + 75, z.z + 75) * s, 22 * s, Color(0.22, 0.74, 0.97, 0.3))
		var p = g.player_pos()
		draw_circle(Vector2(p.x + 75, p.z + 75) * s, 8.0, Color("4ade80"))

# ---------- тема и стили ----------
func sbox(bg: Color, bd: Color, r := 14, bw := 2) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = bd
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 8
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

func make_theme() -> Theme:
	var t = Theme.new()
	t.default_font_size = 24
	t.set_stylebox("normal", "Button", sbox(Color(0.07, 0.15, 0.3, 0.88), Color(0.22, 0.74, 0.97, 0.75)))
	t.set_stylebox("hover", "Button", sbox(Color(0.1, 0.22, 0.42, 0.92), ACC))
	t.set_stylebox("pressed", "Button", sbox(Color(0.15, 0.39, 0.92, 0.95), Color.WHITE))
	t.set_stylebox("disabled", "Button", sbox(Color(0.07, 0.1, 0.16, 0.7), Color(0.2, 0.28, 0.4, 0.6)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color("e6f1ff"))
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.58, 0.7))
	t.set_color("font_color", "Label", Color("dbeafe"))
	t.set_stylebox("background", "ProgressBar", sbox(Color(0.04, 0.07, 0.12, 0.9), Color(0.2, 0.3, 0.45), 8, 1))
	t.set_stylebox("fill", "ProgressBar", sbox(Color(0.2, 0.62, 0.95, 0.95), Color(0.2, 0.62, 0.95, 0.0), 8, 0))
	t.set_stylebox("panel", "PanelContainer", sbox(Color(0.04, 0.08, 0.15, 0.95), ACC, 20, 2))
	return t

func glass(a: float, r: int) -> StyleBoxFlat:
	var s = sbox(Color(0.04, 0.09, 0.17, a), Color(0.22, 0.74, 0.97, 0.5), r, 2)
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

func mk_label(sz := 24, col := Color("dbeafe")) -> Label:
	var l = Label.new()
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = make_theme()
	hudp = PanelContainer.new()
	hudp.add_theme_stylebox_override("panel", glass(0.66, 18))
	hudp.custom_minimum_size = Vector2(560, 0)
	hudp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hudp)
	var v = VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 6)
	hudp.add_child(v)
	var r1 = HBoxContainer.new()
	r1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(r1)
	r1.add_child(icon("shield", 40))
	lbl_rank = mk_label(26, Color.WHITE)
	r1.add_child(lbl_rank)
	var sp = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r1.add_child(sp)
	r1.add_child(icon("coin", 36))
	lbl_cash = mk_label(26, Color("fde68a"))
	r1.add_child(lbl_cash)
	var r2 = HBoxContainer.new()
	r2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(r2)
	lbl_rep = mk_label(20, Color("7b93b8"))
	lbl_rep.custom_minimum_size.x = 150
	r2.add_child(lbl_rep)
	repbar = ProgressBar.new()
	repbar.max_value = 150
	repbar.show_percentage = false
	repbar.custom_minimum_size = Vector2(0, 16)
	repbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	repbar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	repbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r2.add_child(repbar)
	lbl_mis = mk_label(22)
	lbl_mis.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_mis.custom_minimum_size.x = 520
	v.add_child(lbl_mis)
	timebox = HBoxContainer.new()
	timebox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(timebox)
	timebox.add_child(icon("clock", 30))
	lbl_time = mk_label(22, Color("fbbf24"))
	timebox.add_child(lbl_time)
	mini = MiniMap.new()
	mini.g = g
	mini.clip_contents = true
	mini.custom_minimum_size = Vector2(230, 230)
	mini.size = Vector2(230, 230)
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(mini)
	act = Button.new()
	act.pressed.connect(func(): g.do_action())
	var cs = sbox(Color(0.1, 0.25, 0.6, 0.92), ACC, 90, 3)
	cs.shadow_size = 14
	act.add_theme_stylebox_override("normal", cs)
	act.add_theme_stylebox_override("hover", cs)
	act.add_theme_stylebox_override("pressed", sbox(Color(0.2, 0.5, 1.0, 0.98), Color.WHITE, 90, 3))
	act.add_theme_stylebox_override("disabled", sbox(Color(0.07, 0.1, 0.16, 0.55), Color(0.2, 0.28, 0.4, 0.5), 90, 2))
	act.add_theme_font_size_override("font_size", 22)
	add_child(act)
	actic = icon("pc", 70)
	actic.col = Color.WHITE
	act.add_child(actic)
	jb = Button.new()
	jb.pressed.connect(show_brief)
	jb.text = "   Задание"
	add_child(jb)
	var jbi = icon("brief", 36)
	jbi.position = Vector2(14, 14)
	jb.add_child(jbi)
	tl = Label.new()
	tl.visible = false
	tl.add_theme_font_size_override("font_size", 28)
	tl.add_theme_color_override("font_color", Color("e6f1ff"))
	tl.add_theme_stylebox_override("normal", glass(0.85, 14))
	add_child(tl)
	panel = PanelContainer.new()
	panel.visible = false
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	var sc = ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(sc)
	box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	sc.add_child(box)
	add_child(panel)
	audio = AudioStreamPlayer.new()
	add_child(audio)
	show_dialog("Киберпатруль", "Вы в участке. Подойдите к компьютеру у дальней стены (кнопка «Компьютер») и возьмите задание.\n\nЛевая часть экрана — джойстик (чем дальше тянете, тем быстрее бег), правая — камера. Машина стоит на улице у входа.")

func beep(f: float, d: float) -> void:
	audio.stream = g.make_beep(f, d)
	audio.play()

func toast(t: String) -> void:
	tcount += 1
	var my = tcount
	tl.text = " " + t + " "
	tl.visible = true
	await get_tree().create_timer(4.5).timeout
	if my == tcount:
		tl.visible = false

func _process(_d: float) -> void:
	var W = size.x
	var H = size.y
	var sa = DisplayServer.get_display_safe_area()
	var ml = maxf(16.0, float(sa.position.x) * size.x / maxf(1.0, float(DisplayServer.window_get_size().x)))
	hudp.position = Vector2(ml, 14)
	lbl_rank.text = " " + g.rank()
	lbl_cash.text = " %d кр." % g.S.cash
	lbl_rep.text = "Репутация %d" % g.S.rep
	repbar.value = clampf(float(g.S.rep), 0.0, 150.0)
	lbl_mis.text = g.mission_text()
	timebox.visible = g.active != null
	if g.active != null:
		lbl_time.text = " %d с   ошибки %d/2" % [int(g.active.left), g.active.wrong]
	mini.position = Vector2(W - 246, 16)
	jb.position = Vector2(W - 246, 262)
	jb.size = Vector2(230, 64)
	act.position = Vector2(W - 210, H - 220)
	act.size = Vector2(180, 180)
	actic.position = Vector2(55, 22)
	var a = g.action_label()
	act.text = "\n\n\n" + a if a != "" else ""
	act.disabled = (a == "")
	var kk = g.act_kind()
	actic.kind = {"pc": "pc", "car": "car", "exit": "door", "npc": "phone"}.get(kk, "pc")
	actic.col = Color.WHITE if a != "" else Color(0.4, 0.46, 0.56)
	actic.queue_redraw()
	tl.position = Vector2(W / 2.0 - tl.size.x / 2.0, 120)
	var s = not panel.visible
	for n in [act, jb, hudp, mini]:
		n.visible = s
	mini.queue_redraw()
	queue_redraw()

func _draw() -> void:
	if panel.visible:
		return
	var base = jc if jid != -1 else Vector2(190, size.y - 190)
	draw_circle(base, 112, Color(0.04, 0.09, 0.17, 0.45))
	draw_arc(base, 112, 0, TAU, 56, Color(0.22, 0.74, 0.97, 0.8), 3.0)
	draw_arc(base, 70, 0, TAU, 40, Color(0.22, 0.74, 0.97, 0.25), 2.0)
	draw_circle(base + joy * 80, 46, Color(0.15, 0.39, 0.92, 0.92))
	draw_arc(base + joy * 80, 46, 0, TAU, 32, Color.WHITE, 2.0)

func _input(e: InputEvent) -> void:
	if panel.visible:
		return
	if e is InputEventScreenTouch:
		var p = e.position
		if e.pressed:
			if act.get_global_rect().has_point(p) or jb.get_global_rect().has_point(p):
				return
			if p.x < size.x * 0.45 and p.y > size.y * 0.35 and jid == -1:
				jid = e.index
				jc = p
				joy = Vector2.ZERO
			elif p.x >= size.x * 0.45 and lid == -1:
				lid = e.index
		else:
			if e.index == jid:
				jid = -1
				joy = Vector2.ZERO
			if e.index == lid:
				lid = -1
	elif e is InputEventScreenDrag:
		if e.index == jid:
			joy = ((e.position - jc) / 110.0).limit_length(1.0)
		elif e.index == lid:
			look += e.relative
	elif e is InputEventKey and e.pressed and e.keycode == KEY_E:
		g.do_action()

# ---------- панели ----------
func open_panel() -> void:
	panel.visible = true
	g.paused = true
	joy = Vector2.ZERO
	jid = -1
	lid = -1

func close_panel() -> void:
	panel.visible = false
	g.paused = false
	g.release_npc()
	cur = null

func clear() -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()

func L(t: String, col := Color("dbeafe")) -> Label:
	var l = Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_color_override("font_color", col)
	box.add_child(l)
	return l

func B(t: String, cb: Callable, dis := false) -> Button:
	var b = Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(0, 72)
	b.disabled = dis
	b.pressed.connect(cb)
	box.add_child(b)
	return b

func show_dialog(title: String, text: String) -> void:
	open_panel()
	clear()
	L(title, Color("38bdf8"))
	L(text)
	B("Принято", close_panel)

func show_brief() -> void:
	if g.active == null:
		show_dialog("Задание", "Активного задания нет. Возьмите его на компьютере в участке.")
	else:
		var m = g.active.m
		show_dialog(m.title, g.hint_text(m, g.active.shirt) + "\nОсталось целей: " + str(g.left()) + ". Ошибок: " + str(g.active.wrong) + "/2.")

func mtxt(m) -> String:
	var goal = "Проверить указанного гражданина и принять верное решение" if m.tw == "false" else "Найти и проверить нарушителей (%d), принять решение по каждому" % m.on
	return "%s (сложность %d/5)\n%s\nЦель: %s\nМесто: %s\nНаграда: %d кр.\nУспех: все цели проверены верно, отчёт сдан.\nПровал: 2 ошибки, ошибка по цели или время (%d с)." % [m.title, m.df, m.desc, goal, g.BLOCKS[m.b], m.rw, m.tm]

func show_pc(t: int) -> void:
	open_panel()
	clear()
	L("Полицейская система — Киберпатруль", Color("38bdf8"))
	L("%s | реп. %d | %d кр." % [g.rank(), g.S.rep, g.S.cash], Color("7b93b8"))
	var fl = HFlowContainer.new()
	box.add_child(fl)
	for i in TABS.size():
		var b = Button.new()
		b.text = TABS[i]
		b.disabled = (i == t)
		b.custom_minimum_size = Vector2(0, 60)
		b.pressed.connect(show_pc.bind(i))
		fl.add_child(b)
	match t:
		0:
			if g.active != null:
				L(mtxt(g.active.m))
				L("Осталось целей: %d. Ошибок: %d/2." % [g.left(), g.active.wrong], Color("fbbf24"))
				B("Сдать отчёт", func(): g.finish_mission(), g.left() > 0)
				B("Отказаться от задания", func(): g.cancel_mission())
			else:
				var o = g.offers()
				if o.is_empty():
					L("Все доступные задания этой версии выполнены. Следующие миссии кампании пока не написаны.")
				for m in o:
					L(mtxt(m))
					B("Взять задание", g.start_mission.bind(m.id))
		1:
			var mv = MapV.new()
			mv.g = g
			mv.custom_minimum_size = Vector2(560, 560)
			box.add_child(mv)
			L("Голубой круг — зона поиска. Точное место не указано.", Color("7b93b8"))
		2:
			for k in g.S.db:
				var d = g.S.db[k]
				L("%s — %s: %s" % [d.name, d.model, g.TXT[d.st]])
			if g.S.db.is_empty():
				L("Пока пусто. Проверяйте граждан на улице.")
		3:
			for k in g.S.db:
				var d = g.S.db[k]
				L("%s: %s. Решение: %s" % [d.name, g.TXT[d.st], d.dec if d.dec != "" else "нет"])
			if g.S.db.is_empty():
				L("Проверок ещё не было.")
		4:
			for a in g.S.archive:
				L(a)
			if g.S.archive.is_empty():
				L("Архив пуст.")
		5:
			if g.active != null:
				L(g.active.m.title + "\n" + g.hint_text(g.active.m, g.active.shirt))
			else:
				for m in g.offers():
					L(m.title + "\nРайон: " + g.BLOCKS[m.b] + ". Подробности после принятия задания.")
		6:
			for i in g.S.fines.size():
				var f = g.S.fines[i]
				L("%s: %d кр. — %s\nСт. 14 Кодекса цифрового порядка Сити-Вэйл" % [f.name, f.amt, f.st])
				if f.st == "активен":
					B("Обжаловать", func():
						g.appeal(i)
						show_pc(6))
			if g.S.fines.is_empty():
				L("Штрафов нет.")
		7:
			var s = g.S.stats
			L("Проверено телефонов: %d\nОбнаружено VPN: %d\nГраждан без VPN: %d\nВыписано штрафов: %d\nОшибочных решений: %d\nЗавершённых миссий: %d" % [s.chk, s.vpn, s.clean, s.fines, s.wrong, s.miss])
	B("Встать из-за стола", close_panel)

# ---------- проверка телефона ----------
func show_phone(n) -> void:
	cur = n
	open_panel()
	if g.S.resolved.has(n.d.id):
		clear()
		L(n.d.name + ": уже проверен.")
		B("Закрыть", close_panel)
		return
	render_phone(n.d.disp if n.d.scans > 0 else "", false)

func render_phone(st: String, scanning: bool) -> void:
	var n = cur
	clear()
	L("Проверка телефона", Color("38bdf8"))
	L("«" + g.SAY[hash(n.d.id) % g.SAY.size()] + "» — " + n.d.name, Color("7b93b8"))
	L("Модель: " + n.d.model)
	if st == "":
		L("Статус VPN: не проверен", Color("7b93b8"))
	else:
		var col = {"on": Color("fbbf24"), "off": Color("94a3b8"), "none": Color("4ade80"), "unknown": Color("94a3b8"), "sus": Color("a78bfa")}[st]
		L("Статус VPN: " + g.TXT[st], col)
		L("Доп. информация: " + n.d.info, Color("7b93b8"))
	if scanning:
		var pb = ProgressBar.new()
		pb.max_value = 100
		pb.custom_minimum_size = Vector2(0, 40)
		box.add_child(pb)
		create_tween().tween_property(pb, "value", 100.0, 1.7)
		L("Сканирование…")
		return
	if st == "":
		B("Проверить телефон", do_scan)
	else:
		B("Оформить штраф (500 кр.)", func():
			g.decide(true)
			close_panel())
		B("Отпустить", func():
			g.decide(false)
			close_panel())
		if st == "sus" or st == "unknown":
			B("Повторить проверку", do_scan)
	B("Отложить", close_panel)

func do_scan() -> void:
	var n = cur
	render_phone(n.d.disp if n.d.scans > 0 else "", true)
	beep(440, 0.1)
	await get_tree().create_timer(1.7).timeout
	if cur != n or not panel.visible:
		return
	var st = g.scan(n)
	beep(1000 if st == "on" else 660, 0.25)
	render_phone(st, false)