//engine.c

#include "engine.h"

int engine_init(EngineConfig config)
{
	printf("+ Engine core init [%s]\n", config.name);

	if (SDL_Init(SDL_INIT_VIDEO) != 0) 
	{
		printf("Failed to init SDL: %s\n", SDL_GetError());
		return 1;
	}

	SDL_Window* window = SDL_CreateWindow(
		config.name,
		200, 200,
		640, 480,
		SDL_WINDOW_SHOWN);

	if (!window) 
	{
		printf("Failed to create window\n");
		SDL_Quit();
		return 1;
	}

	bool quit = false;
	while(!quit) 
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
		SDL_Surface* surface = SDL_GetWindowSurface(window);
		SDL_FillRect(surface, NULL, SDL_MapRGB(surface->format, 100, 30, 30));
		SDL_UpdateWindowSurface(window);
	}

	printf("- Engine core deinit\n");

	SDL_DestroyWindow(window);
	SDL_Quit();
	return 0;
}