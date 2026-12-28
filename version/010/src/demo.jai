// demo plugin - ez2 w/ sdl
// 2 Dec 2026

#insert #run engine_plugin("demo");

DemoState :: struct {
	show_window := false;
	texture : Texture;
}
demostate : DemoState;

demo_init :: () {
	log("++ Initializing DEMO from our plugin hook.");
	demostate = .{};
	gfx_texture_load_file(*demostate.texture, tprint("%/block.png", paths.asset));
}

demo_deinit :: () {
	log("-- Deinitializing DEMO from our plugin hook.");
	gfx_texture_destroy(*demostate.texture);
}

demo_tick :: (dt : float) {
	if demostate.show_window {
		ImGui.ShowDemoWindow(*demostate.show_window);
	}

	// list sound assets
	ImGui.Begin("Assets - SFX");
	for assets.sounds_table {
		sfx := to_c_string(it.guid);
		defer free(sfx);
		if ImGui.Button(sfx) {
			sound_play(it.guid);
		}
	}
	ImGui.End();

	if input_is_pressed(.Left) 	log("move left");
	if input_is_pressed(.Right) log("move Right");
	if input_is_pressed(.Up) 	log("move up");
	if input_is_pressed(.Down) 	log("move down");

	if input_is_down(.One) {
		log("demo input: 1");
	}

	if input_is_pressed(.Two) {
		log("demo input pressed: 2");
	}

	if input_is_released(.Three) {
		log("demo input released: 3");
	}
}

demo_render :: (dt : float) {
	gfx_draw_square(.{100,100}, .{25,25}, GREEN);
	gfx_draw_texture(*demostate.texture, .{200,100}, .{2,2});
	gfx_draw_square(.{300,100}, .{25,25}, GREEN);
}
