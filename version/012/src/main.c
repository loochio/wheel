//main.c

#include "core/engine.h"

EngineConfig cfg = {
	.name = "cwheel",
	.window_x = 200,
	.window_y = 200,
	.window_w = 640,
	.window_h = 480,
};

int main(void) 
{
	return engine_init(cfg);
}