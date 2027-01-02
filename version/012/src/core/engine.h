// engine.h

#ifndef ENGINE_H
#define ENGINE_H

#include <stdio.h>
#include <stdbool.h>
#include <assert.h>
#include <SDL2/SDL.h>
#include <SDL2/SDL_image.h>

typedef struct EngineConfig
{
	const char* name;
	int window_x;
	int window_y;
	int window_w;
	int window_h;
} EngineConfig;

typedef void (*EngineProc)(void);
typedef void (*EngineProc_Tick)(float dt);

typedef struct EngineSystem
{
	const char* name;
	EngineProc 		proc_init;
	EngineProc 		proc_deinit;
	EngineProc_Tick proc_tick;
	EngineProc_Tick proc_render;
} EngineSystem;

int engine_init(EngineConfig config);

#endif // ENGINE_H