//engine.c

#include "engine.h"
#include "net.h"

#ifdef __EMSCRIPTEN__
#include <emscripten.h>
#endif

#define SYSTEM_COUNT 1
EngineSystem systems[SYSTEM_COUNT];

static SDL_Window* window;
static SDL_Renderer* renderer;

static bool quit = false;


typedef struct Texture
{
	int width;
	int height;
	SDL_Texture* texture;
} Texture;

static Texture tex0;


static void engine_frame(void)
{
	SDL_Event event;
	while(SDL_PollEvent(&event))
	{
		if (event.type == SDL_QUIT)
		{
			quit = true;
		}
	}

	// rendering
	SDL_SetRenderDrawColor(renderer, 100, 30, 100, 255);
	SDL_RenderClear(renderer);

	SDL_Rect dst = { 100, 100, tex0.width, tex0.height };
	SDL_RenderCopy(renderer, tex0.texture, NULL, &dst);

	SDL_RenderPresent(renderer);
}

int engine_init(EngineConfig config)
{
	printf("+ Engine core init [%s]\n", config.name);

	if (SDL_Init(SDL_INIT_VIDEO) != 0) 
	{
		printf("Failed to init SDL: %s\n", SDL_GetError());
		return 1;
	}

	window = SDL_CreateWindow(
		config.name,
		config.window_x, config.window_y,
		config.window_w, config.window_h,
		SDL_WINDOW_SHOWN);

	if (!window) 
	{
		printf("Failed to create window\n");
		SDL_Quit();
		return 1;
	}

	if (!(IMG_Init(IMG_INIT_PNG) & IMG_INIT_PNG))
	{
		printf("IMG_Init failed %s\n", IMG_GetError());
		SDL_Quit();
		return 1;
	}

	assert(!renderer);
	assert(!tex0.texture);
	renderer = SDL_CreateRenderer(window, -1, SDL_RENDERER_ACCELERATED);
	
	//@TODO temp texture loading
	tex0.texture = IMG_LoadTexture(renderer, "assets/img/human.png");

	if (!tex0.texture)
	{
		printf("IMG_LoadTexture failed: %s\n", IMG_GetError());
		return 1;
	}

	SDL_QueryTexture(tex0.texture, NULL, NULL, &tex0.width, &tex0.height);

	// System inits
	systems[0] = SYSTEM_NET;
	for (int idx = 0; idx < SYSTEM_COUNT; ++idx)
	{
		EngineSystem* system = &systems[idx];
		printf("++ System init [%s]\n", system->name);
		if (system->proc_init)
		{
			system->proc_init();
		}
	}

#ifdef __EMSCRIPTEN__
	emscripten_set_main_loop(engine_frame, 0, 1);
	return 0;
#endif

	while(!quit) 
	{
		engine_frame();
	}

	printf("- Engine core deinit\n");

	// System deinits
	for (int idx = 0; idx < SYSTEM_COUNT; ++idx)
	{
		EngineSystem* system = &systems[idx];
		printf("-- System deinit [%s]\n", system->name);
		if (system->proc_deinit)
		{
			system->proc_deinit();
		}
	}

	//@TODO temp texutre
	SDL_DestroyTexture(tex0.texture);

	SDL_DestroyRenderer(renderer);
	SDL_DestroyWindow(window);
	IMG_Quit();
	SDL_Quit();
	return 0;
}
