// main.jai 
//2 Dec 2026 - engine restructuring experiment

main_cfg := EngineConfig.{
	name = "gamei",
	window_x = 300,
	window_y = 100,
	window_width = 640,
	window_height = 480,
	aspect = 640. / 480.,
	clear_color = Vector4.{0.11, 0.11, 0.11, 1},
	world_width = 640,
	world_height = 480,

	font = "OpenSans-BoldItalic.ttf",

	vsync = false,
	fps = 144,
	
	//startup_plugin = STARTUP_PLUGIN, // defined in build.jai
	plugins = EnginePlugin.[
		PLUGIN_DEMO,
		PLUGIN_RECURSE,
		PLUGIN_DEMO2,

		//@TODO will reenable after imgui port
		//PLUGIN_ASSETS,
		//PLUGIN_LEVEL_EDITOR,
	],
};

main :: () {
	engine_init(main_cfg);
}

#load "engine/engine.jai";
#load "demo.jai";
#load "demo2.jai";
#load "game_recurse.jai";

//@TODO renable once we finish porting to SDL + ImGUI
//#load "assets_editor.jai"; 
//#load "level_editor.jai";
