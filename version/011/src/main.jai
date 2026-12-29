// main.jai 
//29 Dec 2026 - v11 engine restructuring experiment

main_cfg := EngineConfig.{
	name = "gamei",
	window_x = 300,
	window_y = 100,
	window_width = 640,
	window_height = 480,
	aspect = 640. / 480.,
	clear_color = Vector4.{0.11, 0.11, 0.11, 1},
	font = "OpenSans-BoldItalic.ttf",
	fps = 144,
	
	//startup_plugin = STARTUP_PLUGIN, // defined in build.jai
	plugins = EnginePlugin.[
		PLUGIN_NET,
		PLUGIN_DEMO,
	],
};

main :: () {
	engine_init(main_cfg);
}

#load "engine/engine.jai";
#load "demo.jai";
#load "net.jai";
