// gfx.h


#ifndef GFX_H
#define GFX_H

#include "engine.h"

SYSTEM(gfx);

typedef struct Texture
{
	int width;
	int height;
	SDL_Texture* texture;
} Texture;


#endif //GFX_H