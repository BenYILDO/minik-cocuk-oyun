extends RefCounted
## UI builders for Köylü İstekleri: the "İstekler" tab of the quests panel and the extra block of the
## request dialog (reward / progress + friendship hearts). Static helpers; `mgr` = request_manager node.

const RD := preload("res://scripts/features/requests/request_data.gd")
const Icons := preload("res://scripts/core/icons.gd")
const GuideDraw := preload("res://scripts/features/guide/guide_draw.gd")


static func hearts_row(n: int, size: float = 32.0, total: int = 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in total:
		var ic := UI.make_icon("heart", size)
		if i >= n:
			ic.modulate = Color(0.35, 0.35, 0.42, 0.3)
		h.add_child(ic)
	return h


## Reward chip for a request: coin price / item / "yardım" (no reward).
static func reward_chip(r: Dictionary, size: int = 28) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	if int(r["coins"]) > 0:
		h.add_child(UI.make_price(int(r["coins"]), size, UI.COL_INK, float(size) + 8.0))
	elif str(r["item_id"]) != "":
		var ic := Icons.resolve(str(r["item_id"]))
		if ic != "":
			h.add_child(UI.make_icon(ic, float(size) + 8.0))
		h.add_child(UI.make_label("%d %s" % [int(r["item_n"]), RD.item_label(str(r["item_id"]))], size - 4, UI.COL_INK, true))
	else:
		h.add_child(UI.make_chip("heart", "Yardım", Color(0.95, 0.45, 0.62), size - 6, float(size)))
		h.add_child(UI.make_label("ödül yok", size - 8, UI.COL_MUTED))
	return h


## Block inside the dialog: what is asked (+ how many you have) and the villager's hearts.
static func dialog_extra(mgr: Node, r: Dictionary) -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	if str(r["kind"]) == "deliver":
		var have := GameState.get_count(RD.need_key(r))
		var ok := have >= int(r["n"])
		row.add_child(UI.make_chip(RD.icon(r), "%d/%d" % [mini(have, int(r["n"])), int(r["n"])],
			UI.COL_GREEN if ok else UI.COL_ORANGE, 28, 40.0))
	elif str(r["state"]) == "active":
		var pr := int(r["progress"])
		var tg := int(r["n"])
		var txt := "%%%d" % pr if str(r["kind"]) == "mow" else "%d/%d" % [pr, tg]
		row.add_child(UI.make_chip(RD.icon(r), txt, UI.COL_BLUE, 28, 40.0))
	row.add_child(reward_chip(r))
	vb.add_child(row)
	var vn := str(r["villager"])
	var hr := hearts_row(int(mgr.call("get_hearts", vn)), 32.0)
	vb.add_child(hr)
	return vb


static func _status(r: Dictionary) -> Array:
	match str(r["state"]):
		"done":
			return ["Tamam", UI.COL_GREEN]
		"active":
			if r.get("returning", false):
				return ["Ödül hazır", UI.COL_GREEN]
			return ["Devam ediyor", UI.COL_BLUE]
	return ["Yeni!", UI.COL_ORANGE]


static func _pin(mgr: Node, r: Dictionary) -> Control:
	var rid := str(r["id"])
	var active := str(mgr.call("tracked_id")) == rid
	var col := UI.COL_ORANGE if active else UI.COL_BLUE
	var b := UI.make_button("", col, Vector2(88, 88), 20)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var d := GuideDraw.new()
	d.set_kind("arrow", Color.WHITE)
	d.outline = col.darkened(0.45)
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	d.offset_left = 22
	d.offset_right = -22
	d.offset_top = 14
	d.offset_bottom = -22
	b.add_child(d)
	b.tooltip_text = "Yol göster"
	b.pressed.connect(func() -> void:
		mgr.call("track", rid)
		var qm := mgr.get_tree().get_first_node_in_group("quest_manager")
		if qm != null and qm.has_method("on_request_tracked"):
			qm.call("on_request_tracked")
		var g := mgr.get_tree().get_first_node_in_group("guide")
		if g != null and g.has_method("set_on") and not bool(g.call("is_on")):
			g.call("set_on", true)
		if g != null and g.has_method("refresh_now"):
			g.call("refresh_now"))
	return b


static func _card(mgr: Node, r: Dictionary) -> Control:
	var st := _status(r)
	var accent: Color = st[1]
	var done := str(r["state"]) == "done"
	var card := UI.make_card(Color(0.93, 0.99, 0.93) if done else Color(1, 1, 1), accent.darkened(0.05))
	card.custom_minimum_size.y = 150
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(96, 96)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ic := RD.icon(r)
	holder.add_child(UI.make_tile(ic if Icons.has(ic) else "heart", 96, accent))
	if done:
		var ck := UI.make_icon("check", 44)
		ck.position = Vector2(58, -8)
		holder.add_child(ck)
	row.add_child(holder)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_theme_constant_override("separation", 4)
	row.add_child(info)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.add_child(UI.make_clamped_label(RD.title(r), 26, UI.COL_INK, 1, true))
	(head.get_child(0) as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(UI.make_chip("", str(st[0]), accent.darkened(0.1), 20, 4))
	info.add_child(head)
	info.add_child(UI.make_clamped_label("%s  -  %s" % [str(r["villager"]), RD.desc(r)], 17, UI.COL_MUTED, 2))
	var pr := int(r["progress"])
	var tg := int(r["n"])
	if str(r["kind"]) == "deliver":
		pr = mini(GameState.get_count(RD.need_key(r)), tg) if not done else tg
	if str(r["kind"]) != "park_tag":
		var pb := HBoxContainer.new()
		pb.add_theme_constant_override("separation", 10)
		var bar := UI.make_progress_bar(pr, tg, UI.COL_GREEN if done else accent, 24)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.add_child(bar)
		var chip_t := "%%%d" % pr if str(r["kind"]) == "mow" else "%d/%d" % [mini(pr, tg), tg]
		pb.add_child(UI.make_chip("", chip_t, accent.darkened(0.1), 22, 4))
		info.add_child(pb)
	info.add_child(reward_chip(r))
	if not done:
		row.add_child(_pin(mgr, r))
	return card


static func _title(text: String, icon_name: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(UI.make_icon(icon_name, 40))
	var l := UI.make_label(text, 30, Color(0.72, 0.36, 0.05), true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(l)
	return h


static func build(mgr: Node) -> Control:
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.add_child(_title("Köylü İstekleri", "heart"))
	var list: Array = mgr.call("get_list")
	if list.is_empty():
		vb.add_child(UI.make_label("Şimdilik istek yok. Köye uğra!", 24, UI.COL_MUTED))
	for r in list:
		vb.add_child(_card(mgr, r as Dictionary))
	var note := HBoxContainer.new()
	note.add_theme_constant_override("separation", 8)
	note.add_child(UI.make_icon("calendar", 28))
	var nl := UI.make_label("Başında ! olan köylüyle konuş. Her sabah yeni istekler gelir.", 20, UI.COL_MUTED)
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.add_child(nl)
	vb.add_child(note)
	vb.add_child(_title("Arkadaşlar", "star"))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 12)
	flow.add_theme_constant_override("v_separation", 10)
	vb.add_child(flow)
	var friends: Array = RD.VILLAGERS
	if mgr.has_method("villager_pool"):
		friends = mgr.call("villager_pool")
	for vn in friends:
		var c := UI.make_card(Color(1, 0.97, 0.97), Color(0.95, 0.75, 0.8))
		c.custom_minimum_size.x = 372
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 2)
		c.add_child(v)
		v.add_child(UI.make_label(str(vn), 24, UI.COL_INK, true))
		var hn := int(mgr.call("get_hearts", str(vn)))
		var hr := hearts_row(hn, 26.0)
		hr.alignment = BoxContainer.ALIGNMENT_BEGIN
		v.add_child(hr)
		flow.add_child(c)
	return vb
