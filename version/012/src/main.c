//main.c

#include "core/engine.h"

/*
EngineConfig cfg := EngineConfig.{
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
*/

int main(void) 
{
	EngineConfig cfg;
	cfg.name = "cwheel";
	int ret = engine_init(cfg);
	return ret;
}