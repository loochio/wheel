/* editor.jai

3 April 2026 - new asset manager + editor

*/

//@TODO migrate to a macro PLUGIN("editor")
editor_plugin := EnginePlugin.{
	name = "editor",
	proc_init 	= editor_init,
	proc_deinit = editor_deinit,
	proc_tick 	= editor_tick,
	proc_render = editor_render,
};

bug := Sprite.{
	texture_guid = "t_bug",
	frame_count = 4,
	frame_size = .{32,32},
	play_length = 0.4,
	flags = SpriteFlags.Initialized,
};

editor_init :: () {
	asset_register("s_bug", *bug);
	sprite_rebuild(*bug);
}

editor_render :: (dt : float) {
	draw_texture("t_human", .{50, 100});
    draw_texture("t_bug", 	.{200, 100});

    sprite_tick(*bug, dt);
    draw_sprite(*bug, .{50, 300});
    draw_sprite(*bug, .{100, window_height*0.9}, scale=.{3,3});
}

editor_deinit :: () {}
editor_tick :: (dt : float) { }
