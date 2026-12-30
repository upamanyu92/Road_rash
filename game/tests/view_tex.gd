extends SceneTree
func _init() -> void: _run.call_deferred()
func _run() -> void:
	var lab := TexLab.new()
	root.add_child(lab)
	lab.open()
	var t := Time.get_ticks_msec()
	await lab.materials(1024)
	lab.close()
	print("baked %d, loaded %d in %d ms, puddle level for a third: %.4f" % [lab.baked, lab.loaded, Time.get_ticks_msec() - t, lab.puddle_level(1.0 / 3.0)])
	var sheet := Image.create(1536, 1024, false, Image.FORMAT_RGBA8)
	var i := 0
	for k: String in ["asphalt1024", "brick1024", "leather", "paint", "noise", "ground"]:
		var im: Image = (lab.tex[k] as ImageTexture).get_image()
		im.clear_mipmaps()
		im.convert(Image.FORMAT_RGBA8)
		var half := Image.create(512, 512, false, Image.FORMAT_RGBA8)
		half.blit_rect(im, Rect2i(0, 0, 256, 512), Vector2i.ZERO)
		for y in 512: for x in 256: var c := im.get_pixel(x + (256 if im.get_width() == 512 else 256), y); half.set_pixel(256 + x, y, Color(c.b, c.a, 0.0) if i < 4 else Color(c.a, c.b, c.g))
		for y in 512: for x in 256: var c := half.get_pixel(x, y); c.a = 1.0; half.set_pixel(x, y, c)
		sheet.blit_rect(half, Rect2i(0, 0, 512, 512), Vector2i((i % 3) * 512, (i / 3) * 512))
		i += 1
	sheet.convert(Image.FORMAT_RGB8)
	sheet.save_png("/tmp/shots/tex.png")
	quit()
