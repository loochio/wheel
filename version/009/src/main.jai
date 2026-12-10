// main.jai 
//2 Dec 2026 - engine restructuring experiment

main_cfg := EngineConfig.{
	name = "gamei",
	x = 300,
	y = 100,
	window_width = 1920,
	window_height = 1080,
	aspect = 640. / 480.,
	bg_color = Vector4.{0.11, 0.11, 0.11, 1},
	world_width = 640,
	world_height = 480,

	font = "OpenSans-BoldItalic.ttf",

	vsync = false,
	fps = 144,
	
	//startup_plugin = STARTUP_PLUGIN, // defined in build.jai
	plugins = EnginePlugin.[
		PLUGIN_RECURSE,
		PLUGIN_DEMO,
		PLUGIN_DEMO2,
		PLUGIN_ASSETS,
		PLUGIN_LEVEL_EDITOR,
	],
};

main :: () {
	engine_init(main_cfg);
}

#load "engine/engine.jai";
#load "demo.jai";
#load "demo2.jai";
#load "game_recurse.jai";
#load "assets_editor.jai";
#load "level_editor.jai";
