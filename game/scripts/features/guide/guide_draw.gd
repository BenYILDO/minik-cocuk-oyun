extends Control
## Tiny vector glyphs for the quest guide (no image assets): kind = arrow | eye | eye_off | disc | edge_arrow | gear.
## Use: var d := GuideDraw.new(); d.kind = "arrow"  (const GuideDraw := preload(".../guide_draw.gd")).

var kind: String = "arrow"
var color: Color = Color(1.0, 0.6, 0.15)
var outline: Color = Color(0.35, 0.18, 0.02)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_kind(k: String, c: Color = Color(-1, 0, 0)) -> void:
	kind = k
	if c.r >= 0.0:
		color = c
	queue_redraw()


func _draw() -> void:
	var s := size
	var c := s * 0.5
	var m := minf(s.x, s.y)
	match kind:
		"arrow":
			# points up; tail + head
			var pts := PackedVector2Array([
				c + Vector2(0, -0.46 * m), c + Vector2(0.4 * m, 0.04 * m), c + Vector2(0.14 * m, 0.04 * m),
				c + Vector2(0.14 * m, 0.44 * m), c + Vector2(-0.14 * m, 0.44 * m), c + Vector2(-0.14 * m, 0.04 * m),
				c + Vector2(-0.4 * m, 0.04 * m)])
			_poly(pts)
		"edge_arrow":
			# triangle sitting just outside a disc of radius ~0.5*size, tip pointing +x
			var r := 0.5 * m
			var pts2 := PackedVector2Array([c + Vector2(r + 22, 0), c + Vector2(r + 2, -15), c + Vector2(r + 2, 15)])
			_poly(pts2)
		"disc":
			draw_circle(c, 0.5 * m - 2.0, outline)
			draw_circle(c, 0.5 * m - 5.0, color)
		"gear":
			# 8-tooth cog with a hole (settings button)
			var pts3 := PackedVector2Array()
			var teeth := 8
			for i in teeth * 4:
				var ang := TAU * float(i) / float(teeth * 4)
				var rr := 0.46 * m if (i % 4) in [0, 1] else 0.33 * m
				pts3.append(c + Vector2(cos(ang), sin(ang)) * rr)
			var closed3 := pts3.duplicate()
			closed3.append(pts3[0])
			draw_colored_polygon(pts3, Color.WHITE)
			draw_polyline(closed3, outline, 3.0, true)
			draw_circle(c, 0.17 * m, outline)
			draw_circle(c, 0.11 * m, color)
		"eye", "eye_off":
			var w := 0.46 * m
			var top := PackedVector2Array()
			var bot := PackedVector2Array()
			for i in 13:
				var t := float(i) / 12.0
				var x := lerpf(-w, w, t)
				var y := (1.0 - pow(2.0 * t - 1.0, 2.0)) * 0.3 * m
				top.append(c + Vector2(x, -y))
				bot.append(c + Vector2(x, y))
			bot.reverse()
			top.append_array(bot)
			draw_colored_polygon(top, Color.WHITE)
			draw_polyline(top, outline, 3.0, true)
			if kind == "eye":
				draw_circle(c, 0.17 * m, Color(0.25, 0.5, 0.9))
				draw_circle(c, 0.08 * m, Color(0.1, 0.1, 0.25))
				draw_circle(c + Vector2(-0.05, -0.05) * m, 0.04 * m, Color.WHITE)
			else:
				draw_line(c + Vector2(-0.4, 0.4) * m, c + Vector2(0.4, -0.4) * m, Color(0.9, 0.2, 0.2), 6.0, true)


func _poly(pts: PackedVector2Array) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_colored_polygon(pts, color)
	draw_polyline(closed, outline, 3.0, true)
