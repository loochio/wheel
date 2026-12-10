// main.jai - 7 Sept 2025

engine_cfg := EngineConfig.{
	name = "Game D",
	world_width = 640,
	world_height = 480,
	window_width = 1920,
	window_height = 1080,
	aspect = 640. / 480.,
	x = 100,
	y = 100,
	bg_color = G_GREY4,
	
	proc_game_init = game_init,
	proc_game_deinit = game_deinit,
	proc_game_tick = game_tick,
	proc_game_render = game_render,

	proc_editor_init = editor_init,
	proc_editor_begin = editor_begin,
	proc_editor_tick = editor_tick,
	proc_editor_render = editor_render,

	startup_level = "level_01",
	startup_mode = .Editor,
	//startup_level = level_0,
	//startup_mode = .Game,
	
	asset_folder = "assets",
	img_folder = "/img",
	font = "OpenSans-BoldItalic.ttf",

	//fps = -1, //144,
	vsync = false,
};


main :: () {
	print("Main Init\n");
	engine_init(engine_cfg);
	game_teardown();
}

#load "game.jai";
#load "editor.jai";
