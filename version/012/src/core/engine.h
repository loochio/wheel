// engine.h

#ifndef ENGINE_H
#define ENGINE_H

#include <stdio.h>
#include <stdbool.h>
#include <SDL2/SDL.h>

typedef struct EngineConfig
{
	const char* name;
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