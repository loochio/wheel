/* main.jai
Game F prototype

29 Nov 2026
Iterations cleaning up code and engine structure.
Backporting updates from newer forked versions (ex ez2)

13 Sept 2025 

Idea: Recusive level warping
Inspirations: Coccoon | Patrick's Parabox

Forked this engine version due to a difficult collection of memory issues that I finally fixed.
I was encountering undefined behavior when toggling between game/editor.
This was due to several cases of double freeing memory. woops
*/

#load "game.jai";
#load "editor.jai";
#load "asset_editor.jai";

ENGINE_CFG :: EngineConfig.{
	name = "Game F2",
	world_width = 640, //1920
	world_height = 480, //1080
	window_width = 1920,
	window_height = 1080,
	aspect = 640. / 480., //1920./1080.
	x = 300,
	y = 100,
	bg_color = Vector4.{.3,.3,.3,1},
	asset_folder = "assets",
	img_folder = "/img",
	font = "OpenSans-BoldItalic.ttf",
	vsync = false,

	startup_plugin = STARTUP_PLUGIN, // defined in build.jai
	plugins = EnginePlugin.[
		PLUGIN_GAME,
		PLUGIN_LVL_EDITOR,
		PLUGIN_ASSETS
	],
};

main :: () {
	engine_init(ENGINE_CFG);
}
