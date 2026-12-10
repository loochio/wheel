// main.jai
// 9 Sept 2025

engine_cfg := EngineConfig.{
	name = "Game E",
	world_width = 640,
	world_height = 480,
	window_width = 1920,
	window_height = 1080,
	aspect = 640. / 480.,
	x = 300,
	y = 100,
	bg_color = G_GREY4,
	
	//@TODO refactor to generic "Plugins"
	proc_game_init 		= game_init,
	proc_game_deinit 	= game_deinit,
	proc_game_begin 	= game_begin,
	proc_game_end 		= game_end,
	proc_game_tick 		= game_tick,
	proc_game_render 	= game_render,

	proc_editor_init 	= editor_init,
	proc_editor_deinit 	= editor_deinit,
	proc_editor_begin 	= editor_begin,
	proc_editor_end 	= editor_end,
	proc_editor_tick 	= editor_tick,
	proc_editor_render 	= editor_render,

	startup_level = "level_01",
	startup_mode = .Editor,
	//startup_mode = .Game,
	
	asset_folder = "assets",
	img_folder = "/img",
	font = "OpenSans-BoldItalic.ttf",

	vsync = false,
};


main :: () {
	engine_init(engine_cfg);
}

#load "game.jai";
#load "editor.jai";
