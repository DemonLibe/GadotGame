class_name StationUI
extends RefCounted
## Оформление экранов станции. Размеры в логических пикселях Godot.

const GOLD := Color("f5b954")
const WHITE := Color("f3ebd7")
const SILVER := Color("bdc9c5")
const LINE := Color("435456")
const INK := Color("10181a")
const PLATE := Color("111c1df7")


static func panel(color: Color, margin := 0) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = color
	st.set_content_margin_all(margin)
	return st


static func sheet() -> StyleBoxFlat:
	var st := panel(PLATE, 24)
	st.content_margin_left = 32
	st.content_margin_right = 32
	st.set_border_width_all(1)
	st.border_width_top = 3
	st.border_color = LINE
	st.shadow_color = Color(0,0,0,.7)
	st.shadow_size = 18
	return st


static func label(text: String, size: int, color: Color, font: Font = null) -> Label:
	var l := HudWidgets.label(text,size,color,font if font else HudWidgets.oswald(500))
	l.add_theme_constant_override("outline_size",0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


static func rule() -> ColorRect:
	var r := ColorRect.new()
	r.custom_minimum_size.y = 1
	r.color = LINE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func button(text: String, action: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(130,38)
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_font_override("font",HudWidgets.oswald(500))
	b.add_theme_stylebox_override("normal",panel(GOLD if primary else Color("273537"),6))
	b.add_theme_stylebox_override("hover",panel(WHITE,6))
	b.add_theme_stylebox_override("pressed",panel(GOLD,6))
	var focus := panel(Color.TRANSPARENT)
	focus.border_color = WHITE
	focus.set_border_width_all(2)
	b.add_theme_stylebox_override("focus",focus)
	b.add_theme_color_override("font_color",INK if primary else WHITE)
	b.add_theme_color_override("font_focus_color",INK if primary else WHITE)
	for state in ["hover","pressed","hover_pressed"]:
		b.add_theme_color_override("font_"+state+"_color",INK)
	b.pressed.connect(action)
	return b


static func key(text: String, width := 44) -> Label:
	var k := label(text,15,WHITE,HudWidgets.mono())
	k.custom_minimum_size = Vector2(width,26)
	k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var cap := panel(Color("243031"),2)
	cap.content_margin_left = 6
	cap.content_margin_right = 6
	cap.border_color = Color("687370")
	cap.border_width_bottom = 2
	k.add_theme_stylebox_override("normal",cap)
	return k


## Рисунок кнопки меняет цвет одновременно с её надписью.
class RouteButton extends Button:
	var symbol: String


	func _init(icon_id: String) -> void:
		symbol = icon_id
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		add_theme_font_override("font",HudWidgets.oswald(500))
		var blank := StyleBoxEmpty.new()
		blank.content_margin_left = 54
		blank.content_margin_right = 36
		for state in ["normal","hover","pressed","disabled"]:
			add_theme_stylebox_override(state,blank)
		var pick := StationUI.panel(StationUI.GOLD)
		pick.corner_radius_bottom_right = 10
		add_theme_stylebox_override("focus",pick)
		add_theme_color_override("font_color",Color("d9deda"))
		add_theme_color_override("font_hover_color",Color("d9deda"))
		for state in ["focus","pressed"]:
			add_theme_color_override("font_"+state+"_color",StationUI.INK)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion and event.relative.length_squared()>0.0 and not has_focus():
			grab_focus()

	func _draw() -> void:
		var active := has_focus()
		var c := StationUI.INK if active else StationUI.SILVER
		var y := roundf(size.y / 2.0)
		if active:
			# Штампованный указатель со скошенным торцом.
			var w := size.x
			var h := size.y
			draw_rect(Rect2(3,0,2,h),Color(0,0,0,.4))
			draw_polyline(PackedVector2Array([Vector2(w-28,y-5),Vector2(w-23,y),Vector2(w-28,y+5)]),c,2,true)
		draw_set_transform(Vector2(27,y))
		match symbol:
			"play":
				draw_colored_polygon(PackedVector2Array([Vector2(-6,-9),Vector2(8,0),Vector2(-6,9)]),c)
			"new":
				draw_rect(Rect2(-8,-8,16,16),c,false,1.6)
				draw_line(Vector2(-5,0),Vector2(5,0),c,2)
				draw_line(Vector2(0,-5),Vector2(0,5),c,2)
			"settings":
				for i in 3:
					var v := -7.0+i*7
					var x := -4.0 if i==1 else 4.0
					draw_line(Vector2(-10,v),Vector2(10,v),c,1.6)
					draw_rect(Rect2(x-2,v-3,4,6),c)
			"keys":
				draw_rect(Rect2(-11,-7,22,14),c,false,1.6)
				for i in 5:
					draw_rect(Rect2(-9+i*4,-4,2,2),c)
					draw_rect(Rect2(-9+i*4,-1,2,2),c)
				draw_line(Vector2(-5,4),Vector2(5,4),c,2)
			"award":
				draw_arc(Vector2(0,-3),6.5,0,TAU,32,c,1.8,true)
				draw_circle(Vector2(0,-3),2.5,c)
				draw_polyline(PackedVector2Array([Vector2(-5,2),Vector2(-6,10),Vector2(0,7),Vector2(6,10),Vector2(5,2)]),c,1.8,true)
			"archive":
				draw_rect(Rect2(-10,-7,20,14),c,false,1.6)
				for x in [-5,5]: draw_circle(Vector2(x,-2),2.5,c)
				draw_line(Vector2(-6,4),Vector2(6,4),c,1.5)
			"exit","back":
				var d := -1 if symbol=="back" else 1
				draw_polyline(PackedVector2Array([Vector2(4*d,-5),Vector2(9*d,0),Vector2(4*d,5)]),c,1.8,true)
				draw_line(Vector2(-4*d,0),Vector2(9*d,0),c,2)
				draw_polyline(PackedVector2Array([Vector2(1*d,-9),Vector2(-9*d,-9),Vector2(-9*d,9),Vector2(1*d,9)]),c,1.8,true)
		draw_set_transform(Vector2.ZERO)
