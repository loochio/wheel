// engine iteration - Dec 2026

v010: port to SDL2 + OpenGL 3.3 core + Dear ImGui (Jai).

Build / run
	compile.bat [editor|assets|release]
	run.bat

Features
	SDL2 window + GL context, vsync option, resize handling
	Batched 2D renderer: one shader, one VBO, flush on texture change
	Textures: stb_image loading, nearest/linear filtering
	Plugin system: demo, recurse (game), demo2
	ImGui debug UI
	Asset manager: textures, sprites, tilemaps, sounds
	Sound, memory pools / arenas, tile grid

Modules (src/engine)
	engine - main loop, window, plugins, assets
	gfx - renderer, colors
	imgui - SDL + GL backend
	tilemap, sound, math, util, memory, paths, ui

Game
	game_recurse - recursive level warping prototype

Status
	Working: window, renderer (quads, sprites, tiles), textures, ImGui
	Stubbed: input, scissor, circles/tris
	Disabled until ported: level editor, asset editor
