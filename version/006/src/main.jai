/* main.jai
GameH prototype
27 Mar 2026

Idea: ???? just programming, gold plating for now
*/

main_cfg := EngineConfig.{
	window_title = "GamaH",
	window_width = 1920,
	window_height = 1080,
	aspect = 640. / 480., //1920./1080.
	x = 300,
	y = 100,
	bg_color = C_GREY3, //Vector4.{.3,.1,.1,1},
	world_width = 640, //1920
	world_height = 480, //1080
	font = "OpenSans-BoldItalic.ttf",
	vsync = false,
	fps_target = 144,
	fps_unlimitted = false,
};

//@TODO bake this into a cmd line arg at launch
wait_for_debugger_to_attach := false;
//wait_for_debugger_to_attach := true;

main :: () {
	log("% main start\n", main_cfg.window_title);

	if wait_for_debugger_to_attach {
		time : s32 = 10000;
		log("waiting for debugger, % (ms)\n", time);
		sleep_milliseconds(time);
	}

	main_cfg.startup_plugin = default_plugin; // default_plugin defined in build.jai
	array_add(*main_cfg.plugins, game_plugin);
	array_add(*main_cfg.plugins, editor_plugin);
	
	engine_init(main_cfg);
	log("% main exitting cleanly.\n", main_cfg.window_title);
}

#load "game.jai";
#load "editor.jai";
