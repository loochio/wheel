/* main.jai - clipit prototype

7 April 2026
clip editor progress
nesting clips with rendering
entity restructuring
	got rid of ECS, annoying friction
	got rid of worlds
	entity == world, with all nested entities living in a root entity/clip

TODO upcoming
	asset parsing for nested entities
	timeline editor
	play clip like a sprite
	nested entity scripts
		Play clip and have child entities execute scripts
	clip validation (circular refs)
	sound assets
	import image to library, needs a file picker widget?

4 April 2026

clipit MVP 
	Clip edit
		place TextureRef asset in stage
	Clip play
		lua interpretter
	Clip feed
		display clip metadata, previews
		click to play
*/

main_cfg := EngineConfig.{
	window_title = "clipit",
	window_width = 1920,
	window_height = 1080,
	aspect = 640. / 480., //1920./1080.
	x = 300,
	y = 100,
	bg_color = BLACK, //Vector4.{.3,.1,.1,1},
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
	array_add(*main_cfg.plugins, editor_plugin);
	array_add(*main_cfg.plugins, feed_plugin);
	array_add(*main_cfg.plugins, player_plugin);
	
	engine_init(main_cfg);
	log("% main() exitting cleanly.\n", main_cfg.window_title);
}

#load "engine.jai";
#load "editor.jai";
#load "feed.jai";
#load "player.jai";
