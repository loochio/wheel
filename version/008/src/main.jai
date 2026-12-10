/* main.jai - clip prototype

10 April 2026 - clip browser, custom cml (clip markup language)
*/

main_cfg := EngineConfig.{
	window_title = "clip",
	window_x = 100,
	window_y = 100,
	window_width = 1920,
	window_height = 1080,
	aspect = 640. / 480.,
	bg_color = Vector4.{0.373, 0.341, 0.31, 1},
	world_width = 640,
	world_height = 480,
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
	array_add(*main_cfg.plugins, browser_plugin);
	
	engine_run(main_cfg);
	log("[%] main() exitting cleanly.\n", main_cfg.window_title);
}

#load "engine.jai";
#load "browser.jai";
