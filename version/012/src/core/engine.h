// engine.h

#ifndef ENGINE_H
#define ENGINE_H

#include <stdio.h>
#include <stdbool.h>
#include <SDL2/SDL.h>

typedef struct EngineConfig
{
	char* name;
} EngineConfig;

int engine_init(EngineConfig config);

#endif // ENGINE_H