// demo2 plugin 
// 3 Dec 2026

PLUGIN_DEMO2 :: EnginePlugin.{
	name = "demo2",
	proc_init 	= demo2_init,
	proc_deinit = demo2_deinit,
	proc_tick 	= demo2_tick,
	proc_render = demo2_render,
};

demo2_init :: () {

}

demo2_deinit :: () {

}

demo2_tick :: (dt : float) {

}

demo2_render :: (dt : float) {
	gfx_draw_square(.{300,300}, .{40,40}, RED);
}
