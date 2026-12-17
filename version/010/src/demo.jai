// demo plugin - ez2 w/ sdl
// 2 Dec 2026

PLUGIN_DEMO :: EnginePlugin.{
	name = "demo",
	proc_init 	= demo_init,
	proc_deinit = demo_deinit,
	proc_tick 	= demo_tick,
	proc_render = demo_render,
};

DemoState :: struct {
	show_window := true;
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
}

demo_render :: (dt : float) {
	gfx_draw_square(.{100,100}, .{25,25}, GREEN);
	gfx_draw_texture(*demostate.texture, .{200,100}, .{2,2});
	gfx_draw_square(.{300,100}, .{25,25}, GREEN);
}
