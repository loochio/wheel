// engine.jai - Portable chunk between projects
// v010 - 10 Dec 2026
// SDL, imgui port

#import "Basic";
#import "System";
#import "File";
#import "File_Utilities";
#import "String";
#import "Math";
#import "Random";
#import "Hash_Table";
#import "Hash";

#import "SDL";
#load "imgui.jai";

#load "paths.jai";
#load "math.jai";
#load "util.jai";
#load "memory.jai";
#load "gfx.jai";
#load "sound.jai";
#load "tilemap.jai";

// Initial engine configs passed in when starting the main exe.
EngineConfig :: struct {
	name : string = "Default";
	window_x : s32 = 0;
	window_y : s32 = 0;
	window_width : s32 = 640; //@TODO remove
	window_height : s32 = 480;
	
	aspect : float; 
	clear_color := WHITE;

	//@TODO needs a bit of cleanup with how we're combining these paths across the project
	asset_folder := "assets";
	img_folder := "/img";

	font : string;
	fps := 144;
	vsync := true;

	plugins : [] EnginePlugin;
	startup_plugin : string;

	//@TODO remove these weird world configs
	world_width := 640; 
	world_height := 480;
}
cfg : EngineConfig;

EngineProc :: #type ();
EngineProc_Tick :: #type (dt : float);

// Plugin configurations (ex Game, Editor, AssetEditor)
EnginePlugin :: struct {
	name : string;
	proc_init 	: EngineProc;
	proc_deinit : EngineProc;
	proc_tick 	: EngineProc_Tick;
	proc_render : EngineProc_Tick;
}

// Application runtime state.
EngineApp :: struct {
	// window
	width := 0;
	height := 0;
	center : Vector2;
	size : Vector2;
	aspect := 1.0;
	quit := false;
	
	// Input
	mouse_pos_window : Vector2;
	ui_hit_this_frame := false;

	// rendering
	ENABLE_FRUSTRUM_CULLING :: false;
	WINDOW_SCALE_DEFAULT :: 1.;
	forced_window_scale_x := WINDOW_SCALE_DEFAULT;
	forced_window_scale_y := WINDOW_SCALE_DEFAULT;
	clear_color := WHITE;

	// time
	TIME_DT_MAX 	: float : 0.15;
	time_dt 		: float = 0.;
	time_prev		: float = 0.;
	fps 			: float = 0.;

	// plugin
	active_plugin : *EnginePlugin;

	// ui
	font_factor := 0.025;
	font_height := 0;

	debug_ui_enabled := true;
}
app := EngineApp.{};

engine_init :: (in_config : EngineConfig) {
	log("Initializing ENGINE core\n");
	cfg = in_config;

	SDL_Init(SDL_INIT_VIDEO);

	// GL attributes must be set before the window / context are created.
	SDL_GL_SetAttribute(SDL_GL_CONTEXT_MAJOR_VERSION, 3);
	SDL_GL_SetAttribute(SDL_GL_CONTEXT_MINOR_VERSION, 3);
	SDL_GL_SetAttribute(SDL_GL_CONTEXT_PROFILE_MASK, xx SDL_GL_CONTEXT_PROFILE_CORE);
	SDL_GL_SetAttribute(SDL_GL_DOUBLEBUFFER, 1);

	window := SDL_CreateWindow("Engine SDL", 
		cfg.window_x, //SDL_WINDOWPOS_CENTERED, 
		cfg.window_y, //SDL_WINDOWPOS_CENTERED, 
		cfg.window_width, cfg.window_height, 
		SDL_WINDOW_OPENGL|SDL_WINDOW_RESIZABLE);

    if window == null {
        log_error("Could not create window: %", to_string(SDL_GetError()));
        return;
    }

    log("Successfully created SDL window.");

    gl_context := SDL_GL_CreateContext(window);
    if !gl_context {
        log_error("Could not create OpenGL context: %", to_string(SDL_GetError()));
        return;
    }

    gl_load(*gl, SDL_GL_GetProcAddress);
    SDL_GL_SetSwapInterval(ifx cfg.vsync then cast(s32)1 else cast(s32)0);
	
	gfx_init();

	imgui_context := ImGui.CreateContext();
	ImGui_ImplSdl_Init(window);
	ImGui.StyleColorsClassic();
	io := ImGui.GetIO();

	app.width = cfg.window_width;
	app.height = cfg.window_height;
	app.clear_color = cfg.clear_color;
	app_resize_viewport();

	paths_init();
	sound_init();
	assets_init();
	terminal_init();
	plugin_init_default();

	while !app.quit {
		reset_temporary_storage();
	
		event: SDL_Event;
        while SDL_PollEvent(*event) {
        	ImGui_ImplSdl_ProcessEvent(*event);

        	// window quit
            if event.type == SDL_QUIT {
            	app.quit = true;
            }
            if event.type == SDL_WINDOWEVENT 
            	&& event.window.event == SDL_WINDOWEVENT_SIZE_CHANGED
            	&& event.window.windowID == SDL_GetWindowID(window) 
        	{
        		app.width = event.window.data1;
        		app.height = event.window.data2;
        		app_resize_viewport();
        		//@TODO SDL port engine_ui_resize();
        	}
            if event.type == SDL_WINDOWEVENT 
            	&& event.window.event == SDL_WINDOWEVENT_CLOSE 
            	&& event.window.windowID == SDL_GetWindowID(window) 
        	{
                app.quit = true;
            }
        }

        ImGui_ImplSdl_NewFrame(window);

    	// time updates
    	time_now := cast(float) seconds_since_init();
		app.time_dt = min(time_now - app.time_prev, app.TIME_DT_MAX);
		app.time_prev = time_now;
    	app.fps = 1.0 / app.time_dt;

    	//@TODO SDL port
		// window resizing
		//for get_window_resizes() {
        //    //update_window(it.window);
        //    if it.window == app.type {
        //        should_reinit := (it.width != app.width) || (it.height != app.height);
        //        app.width  = it.width;
        //        app.height = it.height;
//
        //        if should_reinit {
        //        	engine_ui_resize();
        //        	app_resize_viewport();
        //        }
        //    }
        //}

    	update_mouse();
    	sound_update();
   		app.active_plugin.proc_tick(app.time_dt);

		// ~~~ rendering ~~~ 
		ImGui.Render();
        glClearColor(app.clear_color.x, app.clear_color.y, app.clear_color.z, app.clear_color.w);
        glClear(GL_COLOR_BUFFER_BIT);

        gfx_begin_frame(xx app.width, xx app.height);
        app.active_plugin.proc_render(app.time_dt);
        gfx_end_frame();
        ImGui_ImplSdl_RenderDrawLists(ImGui.GetDrawData());
        
        SDL_GL_SwapWindow(window);

		//@TODO proper fps
		//https://github.com/QuattroMusic/6502-Simulator/blob/main/src/engine/core.jai#L49-L65
		if cfg.fps != -1 {
			delay : s32 = cast(s32)((1.0 / cfg.fps) * 1000);
			sleep_milliseconds(delay);
		}
	}

	log("Teardown ENGINE core\n");
	sound_player_shutdown();
	app.active_plugin.proc_deinit();
	assets_deinit();

	ImGui_ImplSdl_Shutdown();
    ImGui.DestroyContext(imgui_context);
    gfx_deinit();

	SDL_GL_DeleteContext(gl_context);
    SDL_DestroyWindow(window);
    SDL_Quit();
}

plugin_init :: (plugin : string) {
	prev := app.active_plugin;
	for cfg.plugins {
		if plugin == it.name {
			app.active_plugin = *it;
			break;
		}
	}

	if prev != null {
		log("-Plugin [%] - DEINIT\n", prev.name);
		prev.proc_deinit();
	}

	log("+Plugin [%] - INIT\n", app.active_plugin.name);
	app.active_plugin.proc_init();
}

plugin_init_default :: () {
	assert(cfg.plugins.count > 0);
	plugin_init(cfg.plugins[0].name);
}

//@TODO SDL port
is_input_down :: (code : s64) -> bool { return false; }
is_input_pressed :: (code : s64, consume_input := false) -> bool { return false; }
is_input_released :: (code : s64) -> bool { return false; }

//is_input_pressed :: (key : Key_Code, consume_input := false) -> bool {
//	result := input_button_states[key] & .START != 0;
//
//	if result && consume_input {
//		input_button_states[key] &= ~.START;
//	}
//
//	return result;
//}
//
//is_input_down :: (key : Key_Code) -> bool {
//	return input_button_states[key] & .DOWN != 0;
//}
//
//is_input_released :: (key : Key_Code) -> bool {
//	return input_button_states[key] & .END != 0;
//}

app_resize_viewport :: () {
	if app.height == 0 return;

	app.aspect = app.width / cast(float)app.height;
	app.center = Vector2.{app.width/2., app.height/2.};
	app.size = Vector2.{xx app.width, xx app.height};
}

get_window_aspect_scale :: () -> float {
	if app.aspect > cfg.aspect {
		return app.height / cast(float)cfg.world_height;
	}
	else {
		return app.width / cast(float)cfg.world_width;
	}
}

scalar_to_window :: (value : float) -> float {
	return value * get_window_aspect_scale() * app.forced_window_scale_x;
}

vec_to_window :: (window_pos : Vector2) -> Vector2 {
	result := window_pos;
	scale := get_window_aspect_scale();
	result.x *= scale * app.forced_window_scale_x;
	result.y *= scale * app.forced_window_scale_y;
	result.x += app.width/2.;
	result.y += app.height/2.;
	return result;
}

update_mouse :: (){
	//@TODO SDL port
	x, y, success := 0, 0, false;
	//x, y, success := get_mouse_pointer_position();
	if success {
		app.mouse_pos_window.x = cast(float)x;
		app.mouse_pos_window.y = cast(float)(app.height - y); // invery mouse y to start at bottom
	}
}

// ~~~~~~~ Asset Management ~~~~~~~ 

MAX_ASSETS_DEFAULT 	:: 1024;
MAX_ASSETS_TEXTURES :: MAX_ASSETS_DEFAULT;
MAX_ASSETS_SPRITES 	:: MAX_ASSETS_DEFAULT;
MAX_ASSETS_SOUNDS 	:: MAX_ASSETS_DEFAULT;

AssetManager :: struct {
	//@TODO do we get rid of the Pool since we have this Table now?
	textures : Pool(TextureAsset, MAX_ASSETS_TEXTURES); 
	texture_table : Table(string, *TextureAsset);

	sprites : Pool(Sprite, MAX_ASSETS_SPRITES);
	sprite_table : Table(string, *Sprite);

	sounds : Pool(SoundAsset, MAX_ASSETS_SOUNDS);
	sounds_table : Table(string, *SoundAsset);
}
assets : AssetManager;

assets_init :: () {
	log("Loading ALL available assets | dir=%\n", paths.asset);
	assets = .{};

	//@CLEAN
	//init(*assets.texture_table, MAX_ASSETS_TEXTURES);
	//init(*assets.sprite_table, MAX_ASSETS_SPRITES);
	//init(*assets.sounds_table, MAX_ASSETS_SOUNDS);

	files := file_list(paths.asset);
	for files {
		path := parse_path(it);
		assert(path.words.count > 0);
		filename := path.words[path.words.count-1];

		if contains(filename, TEXTURE_EXT) 	texture_load(filename);
		if contains(filename, SPRITE_EXT) 	sprite_load(filename);
		if contains(filename, SOUNDS_EXT) 	sound_load(filename);
	}

	// assets loaded, time to resolve intra-asset dependencies
	for assets.sprites {
		sprite_resolve(it);
	}

	tilemaps_init();
}

assets_deinit :: () {
	log("Resetting Asset Management\n");

	tilemaps_deinit();

	pool_reset(*assets.textures);
	table_reset(*assets.texture_table);

	pool_reset(*assets.sprites);
	table_reset(*assets.sprite_table);

	pool_reset(*assets.sounds);
	table_reset(*assets.sounds_table);
}


// ~~~~~~~ Texture Assets ~~~~~~~ 

TextureAsset :: struct {
	VERSION 		:: 1;
	guid 			: string;
	path 			: string; //relative path of this asset
	source_path 	: string; //path to source image this asset wraps

	//@TODO SDL port
	texture 		: Texture;
}

TEXTURE_EXT :: "tasset";

is_valid :: (tx : *TextureAsset) -> bool {
	return is_valid(tx.guid);
}

get_texture :: (guid : string) -> *TextureAsset {
	success, result := table_find(*assets.texture_table, guid);
	assert(success, "GUID not found: %", guid);
	return result;
}

texture_alloc :: () -> *TextureAsset {
	return pool_alloc(*assets.textures);
}

texture_save :: (tx : *TextureAsset) {
	builder: String_Builder;
	init_string_builder(*builder);

	ver := tx.VERSION;
	append(*builder, cast(*u8)*ver, size_of(s64));

	guid_len := cast(*u8)*tx.guid.count;
	append(*builder, guid_len, size_of(s64));
	append(*builder, tx.guid);

	src_len := cast(*u8)*tx.source_path.count;
	append(*builder, src_len, size_of(s64));
	append(*builder, tx.source_path);

	path := tprint("%/%.%", cfg.asset_folder, tx.guid, TEXTURE_EXT);
	write_entire_file(path, *builder);
	reset(*builder);
	log("Saved %\n", path);

	if !table_contains(*assets.texture_table, tx.guid) {
		log("\tTexture table, initial update, %", tx.guid);
		table_set(*assets.texture_table, tx.guid, tx);
	}
}

texture_load :: (filename : string) -> *TextureAsset{
	path := tprint("%/%", cfg.asset_folder, filename);
	buffer, success := read_entire_file(path);

	if !success {
		log_error("Failed to load asset: %\n", path);
		return null;
	}

	tx := texture_alloc();

	// version
	VERSION := 0;
	consume_u8_and_length(*buffer, cast(*u8)*VERSION, size_of(s64));
	assert(VERSION == tx.VERSION, "ver=%", VERSION);

	// guid
	guid_len := 0;
	consume_u8_and_length(*buffer, cast(*u8)*guid_len, size_of(s64));
	tx.guid = alloc_string(guid_len);
	consume_u8_and_length(*buffer, tx.guid.data, guid_len);

	tx.path = sprint("%/%.%", cfg.asset_folder, tx.guid, TEXTURE_EXT);
	
	// texture source
	src_len := 0;
	consume_u8_and_length(*buffer, cast(*u8)*src_len, size_of(s64));
	tx.source_path = alloc_string(src_len);
	consume_u8_and_length(*buffer, tx.source_path.data, src_len);

	texture_load_from_src(tx);
	
	assert(!table_contains(*assets.texture_table, tx.guid), "%", tx.guid);
	table_set(*assets.texture_table, tx.guid, tx);

	return tx;
}

texture_load_from_src :: (tx : *TextureAsset) {
	load_raw_texture(tx.source_path, *tx.texture);
}

load_raw_texture :: (name : string, out : *Texture) -> bool{
	path := tprint("%/%", paths.img, name);
	return gfx_texture_load_file(out, path);
}

texture_rename :: (tx : *TextureAsset, guid : string) {
	string_reset(*tx.guid);
	tx.guid = sprint(guid);
	string_reset(*tx.path);
	tx.path = sprint("%/%.%", cfg.asset_folder, guid, TEXTURE_EXT);
}


// ~~~~~~~ Sprites ~~~~~~~ 

Sprite :: struct {
	VERSION :: 2;
	guid : string;
	path : string;
	texture_guid : string; 	// serialized, should be a T_* string

	frame_count := 1;
	frame_size : Vector2;
	play_length : float = 1.;
	loop := true;
	default_flip_x := false;
	default_flip_y := false;
	offset : Vector2; // window_space
	tint := WHITE;
	shader_type : u32 = 0; //@TODO  ShaderTexture.Default, maintaining for serializers

	// runtime values
	initialized := false; //@TODO convert these bools to enum_flags
	resolved := false;
	texture_asset : *TextureAsset;	// pointer to our texture pool
	texture : *Texture; //@TODO remove for above asset ref

	frames : [..] SpriteFrame;
	frame_current := 0;
	play_position : float = 0.;
	play_rate : float = 1.;
	playing := true;
	visible := true;
	flip_x := false;
	flip_y := false;
	tint_mult := WHITE; //@TODO come back to this to make sure we're setting the right value
}

SpriteFrame :: struct {
	index := 0;
	coords : Box;
	play_length : float = 0;
	play_start : float = 0;
}

SPRITE_EXT :: "sasset";

sprite_alloc :: () -> *Sprite {
	sprite := pool_alloc(*assets.sprites);
	sprite.initialized = true;
	return sprite;
}

sprite_free :: (sprite : *Sprite) {
	string_reset(*sprite.guid);
	string_reset(*sprite.path);
	string_reset(*sprite.texture_guid);
	array_reset(*sprite.frames);
	sprite.initialized = false;
	pool_remove(*assets.sprites, sprite);
}

is_valid :: (sprite : *Sprite) -> bool {
	return sprite.initialized;
}

get_sprite :: (guid : string) -> *Sprite {
	success, result := table_find(*assets.sprite_table, guid);
	assert(success, "%", guid);
	return result;
}

sprite_save :: (asset : *Sprite) {
	builder: String_Builder;
	init_string_builder(*builder);

	ver := asset.VERSION;
	append(*builder, cast(*u8)*ver, size_of(s64));
	append(*builder, cast(*u8)*asset.frame_count, size_of(s64));
	append(*builder, cast(*u8)*asset.frame_size, size_of(Vector2));
	append(*builder, cast(*u8)*asset.play_length, size_of(float));
	append(*builder, cast(*u8)*asset.offset, size_of(Vector2));
	append(*builder, cast(*u8)*asset.tint, size_of(Vector4));
	append(*builder, cast(*u8)*asset.loop, size_of(u8));
	append(*builder, cast(*u8)*asset.default_flip_x, size_of(u8));
	append(*builder, cast(*u8)*asset.default_flip_y, size_of(u8));
	append(*builder, cast(*u8)*asset.shader_type, size_of(u32));

	name_len := cast(*u8)*asset.guid.count;
	append(*builder, name_len, size_of(s64));
	append(*builder, asset.guid);

	src_len := cast(*u8)*asset.texture_guid.count;
	append(*builder, src_len, size_of(s64));
	append(*builder, asset.texture_guid);

	// write the final file
	path := tprint("%/%.%", cfg.asset_folder, asset.guid, SPRITE_EXT);
	write_entire_file(path, *builder);
	reset(*builder);
	log("Saved %\n", path);

	if !table_contains(*assets.sprite_table, asset.guid) {
		log("\tSprite table, initial update, %", asset.guid);
		table_set(*assets.sprite_table, asset.guid, asset);
	}
}

sprite_load :: (filename : string) -> *Sprite {
	path := tprint("%/%", cfg.asset_folder, filename);
	buffer, success := read_entire_file(path);

	if !success {
		log_error("Failed to load asset: %\n", path);
		return null;
	}

	spr := sprite_alloc();

	// version migration
	VERSION := 0;
	consume_u8_and_length(*buffer, cast(*u8)*VERSION, size_of(s64));
	
	// version mismatch, migrate our sprite
	if VERSION != spr.VERSION {
		if VERSION == 1 {
			//sprite_load_migration_v1_to_v2(spr, buffer);
			return spr;
		}
		assert(false, "Failed to migrate version=%", spr.VERSION);
		return null;
	}

	assert(VERSION == spr.VERSION, "ver=%", VERSION);
	consume_u8_and_length(*buffer, cast(*u8)*spr.frame_count, size_of(s64));
	consume_u8_and_length(*buffer, cast(*u8)*spr.frame_size, size_of(Vector2));
	consume_u8_and_length(*buffer, cast(*u8)*spr.play_length, size_of(float));
	consume_u8_and_length(*buffer, cast(*u8)*spr.offset, size_of(Vector2));
	consume_u8_and_length(*buffer, cast(*u8)*spr.tint, size_of(Vector4));
	consume_u8_and_length(*buffer, cast(*u8)*spr.loop, size_of(u8));
	consume_u8_and_length(*buffer, cast(*u8)*spr.default_flip_x, size_of(u8));
	consume_u8_and_length(*buffer, cast(*u8)*spr.default_flip_y, size_of(u8));
	consume_u8_and_length(*buffer, cast(*u8)*spr.shader_type, size_of(u32));
	
	// guid
	guid_len := 0;
	consume_u8_and_length(*buffer, cast(*u8)*guid_len, size_of(s64));
	spr.guid = alloc_string(guid_len);
	consume_u8_and_length(*buffer, spr.guid.data, guid_len);

	//@TODO we aren't using this, we just define the path up there in sprite_save(..)
	spr.path = sprint("%/%.%", cfg.asset_folder, spr.guid, SPRITE_EXT);
	
	// texture source
	src_len := 0;
	consume_u8_and_length(*buffer, cast(*u8)*src_len, size_of(s64));
	spr.texture_guid = alloc_string(src_len);
	consume_u8_and_length(*buffer, spr.texture_guid.data, src_len);

	assert(!table_contains(*assets.sprite_table, spr.guid), "%", spr.guid);
	table_set(*assets.sprite_table, spr.guid, spr);

	return spr;
}

// set the raw texture pointer, recreate our frame array
sprite_resolve :: (sprite : *Sprite) {
	sprite.texture_asset = get_texture(sprite.texture_guid);

	if sprite.texture_asset == null {
		log_error("\tSprite texture not set yet. GUID=%\n", sprite.guid);
		return;
	}
	
	sprite.texture = *sprite.texture_asset.texture;
	assert(sprite.texture != null);

	// initialize frames once we have a valid texture
	array_reset(*sprite.frames);

	fsize := sprite.frame_size;
	flength := sprite.play_length / sprite.frame_count;
	fstart := 0.;
	for 0..sprite.frame_count-1 {
		frame := array_add(*sprite.frames);
		frame.index = it;
		frame.coords = Box.{x=fsize.x*it, y=0, w=fsize.x, h=fsize.y};
		frame.play_length = flength;
		frame.play_start = fstart;
		fstart += frame.play_length;
	}

	sprite.resolved = true;
}

sprite_set_guid :: (sprite : *Sprite, guid : string) {
	string_reset(*sprite.guid);
	sprite.guid = sprint(guid);
	string_reset(*sprite.path);
	sprite.path = sprint("%/%.%", cfg.asset_folder, guid, SPRITE_EXT);
}

sprite_set_texture_guid :: (sprite : *Sprite, guid : string) {
	string_reset(*sprite.texture_guid);
	sprite.texture_guid = sprint(guid);
	sprite_resolve(sprite);
}

sprite_set_frame_count :: (sprite: *Sprite, frame_count : s64) {
	sprite.frame_count = frame_count;
	sprite_resolve(sprite);
}

sprite_set_frame_width :: (sprite: *Sprite, width : float) {
	sprite.frame_size.x = width;
	sprite_resolve(sprite);
}

sprite_set_frame_height :: (sprite: *Sprite, height : float) {
	sprite.frame_size.y = height;
	sprite_resolve(sprite);
}

sprite_set_play_length :: (sprite : *Sprite, length : float) {
	sprite.play_length = length;
	sprite_resolve(sprite);
}

sprite_step :: (sprite : *Sprite) {
	if !sprite.initialized return;

	if sprite.frame_current+1 >= sprite.frames.count {
		if sprite.loop {
			sprite_reset(sprite);
		}
		else {
			sprite.playing = false;
		}
		return;
	}
	sprite.frame_current += 1;
}

sprite_tick :: (sprite : *Sprite, dt : float) {
	if !sprite.initialized return;
	if !sprite.resolved return;
	if !sprite.playing return;

	sprite.play_position += (dt * sprite.play_rate);
	fc := sprite.frame_current;
	frame := sprite.frames[fc];
	if sprite.play_position > (frame.play_start + frame.play_length) {
		sprite_step(sprite);
	}
} 

sprite_reset :: (sprite : *Sprite) {
	sprite.frame_current = 0;
	sprite.play_position = 0;
}

sprite_play :: (sprite : *Sprite, play_rate := 1.) {
	sprite.playing = true;
	sprite.play_rate = play_rate;
}

sprite_pause :: (sprite : *Sprite) {
	sprite.playing = false;
}

sprite_resume :: (sprite : *Sprite) {
	sprite.playing = true;
}

// Moving this out of the main loop for readability
debug_rendering :: () {
	if !app.debug_ui_enabled return;

	draw_text :: (line : s64, format_string: string, args: .. Any) {
		text := tprint(format_string, ..args);

		//@TODO SDL port
		//text_width := prepare_text(app.font, text);
		//text_x := app.width - text_width;
	    //text_y := app.height - app.font.character_height * line;
	    //draw_prepared_text(app.font, text_x, text_y, RED);
	}
	draw_text(1, "fps=%", formatFloat(app.fps, trailing_width=2));
}

// ~~~~~ Terminal ~~~~~

TerminalCommand :: struct {
	cmd : string;
	proc : TerminalCmdProc;
}

EngineTerminal :: struct {
	enabled := false;
	cmds : [..] TerminalCommand;
	prompt : string;
	id : s64;

	//@TODO SDL port
	//auto_complete := Auto_Complete.{terminal_cmds_auto_complete, null};
}
terminal : EngineTerminal;

TerminalCmdProc :: #type (args: .. Any);

terminal_cmds_auto_complete :: (input: string, data: *void) -> (results: [] string, longest_match_length: int) {
    results: [..] string;
    longest_match_length := 0;
	for terminal.cmds {
        count := begins_with_count(it.cmd, input);
        if count == input.count {
            array_add(*results, it.cmd);
            longest_match_length = max(longest_match_length, input.count);
        }
        longest_match_length = max(longest_match_length, count);
    }
    return results, longest_match_length;
}

// copied from GetRect/example.jai
begins_with_count :: (str: string, prefix: string) -> int {
    for 0..prefix.count-1 {
        if it >= str.count return it;

        ca := to_lower(str[it]);
        cb := to_lower(prefix[it]);
        if ca != cb return it;
    }
    return prefix.count;
}

terminal_register :: (cmd : string, proc : TerminalCmdProc) {
	// skip duplicates
	for terminal.cmds { 
		if it.cmd == cmd 
			return; 
	}

	result := TerminalCommand.{ cmd, proc };
	array_add(*terminal.cmds, result);
}

terminal_unregister :: (cmd : string)
{
	//@TODO unregister + cleanup
}

terminal_init :: () {
	#if !DEVELOPER return;

	terminal_register("help", (args: .. Any) {
		log("Registered Commands");
		for terminal.cmds {
			log("\t%\n", it.cmd);
		}
	});

	terminal_register("plugin", (args: .. Any) { 
		if args.count == 1 {
			arg := args[0];
			name := tprint("%", arg);
			plugin_init(name); 
		}
	});

	terminal_register("plugin_list", (args: .. Any) { 
		log("Registered plugins:");
		for cfg.plugins {
			log("\t%", it.name);
		}
	});

	terminal_register("assets_reload", (args: .. Any) { 
		assets_deinit();
		assets_init();
	});

	terminal_register("toggle_ui", (args: .. Any) { app.debug_ui_enabled = !app.debug_ui_enabled; });
	terminal_register("mute", (args: .. Any) { sound_mute_toggle(); });
	terminal_register("fps_limit", (args: .. Any) {  cfg.fps = ifx cfg.fps == -1 then 144 else -1; });

}

terminal_deinit :: () {
	for terminal.cmds {
		terminal_unregister(it.cmd);
	}
}

terminal_render :: (dt : float) {
	if is_input_pressed(96 /*`*/)  	{ 
		terminal.enabled = !terminal.enabled;
		terminal.id += 1;
	}

	if !terminal.enabled return;

	/* @TODO SDL port
	k := app.height * .1;
	w := cast(float)app.width;
	r := get_rect(0, 0, w, app.font.character_height*1.35);
	text_theme := app.theme.text_input_theme;
	text_theme.alignment = .Left;
	text_theme.font = app.font;
	action, input := text_input(r, 
		terminal.prompt, 
		*text_theme, 
		identifier=terminal.id, 
		input_action=.ACTIVATE, 
		auto_complete=terminal.auto_complete);

	// process console cheats
	if action & .ENTERED  {
		terminal.id += 1;
		terminal.prompt = "";
		found, cmd, args := split_from_left(input, " ");

		//@TODO clean up the ugly duplicated code
		//@OPTIMIZE faster lookup with a hash map
		if found {
			for terminal.cmds { 
				if cmd == it.cmd {
					it.proc(args); 
					terminal.enabled = false;
					break;
				}
			}
		}
		else {
			for terminal.cmds { 
				if input == it.cmd {
					 it.proc(); 
					 terminal.enabled = false;
					 break;
				}
			}
		}
	}
	*/
}