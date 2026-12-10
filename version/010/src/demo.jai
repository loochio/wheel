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
}
demostate : DemoState;

demo_init :: () {
	log("++ Initializing DEMO from our plugin hook.");
	demostate = .{};
}

demo_deinit :: () {
	log("-- Deinitializing DEMO from our plugin hook.");
}

demo_tick :: (dt : float) {
	if demostate.show_window {
		ImGui.ShowDemoWindow(*demostate.show_window);
	}
}

demo_render :: (dt : float) {
	gfx_draw_square(.{100,100}, .{25,25}, GREEN);
}
