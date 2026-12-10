/* engine.jai - Portable chunk between projects
v0.10 / started 4 April 2026

7 April 2026
lots of entity/clip iterations
ecs ended up being a lot of friction

4 April 2026 
clip it mvp

initial overhaul of asset manager.
	less hard coding, more generalized types
	[X] TextureRefs + asset serializing
	[X] Sprite as Asset types
	[ ] Sprite serializers
	[ ] Sound asset port

~~ Features ~~
plugins (game, editor, etc)
2d rendering
asset management
sound
grids,  tilegrids
UI
terminal + cheats
physics, collision detection
textures, sprites, weird color pallet tint shader

~~ Future Ideas ~~
1. networking
2. 3d renderer
3. ClipIt = lua interpreter, content stream

*/

EngineConfig :: struct {
	window_title : string = "Default";
	window_width := 640;
	window_height := 480;
	aspect : float; 
	x := 0;
	y := 0;
	bg_color := WHITE;
	world_width := 640;
	world_height := 480;
	font : string;
	fps_target := 144;
	fps_unlimitted := false;
	vsync := true;
	plugins : [..] EnginePlugin;
	startup_plugin : string;
}
config : EngineConfig;

EngineProc 		:: #type ();
EngineProc_Tick :: #type (dt : float);

EnginePlugin :: struct {
	name : string;
	proc_init 	: EngineProc;
	proc_deinit : EngineProc;
	proc_tick 	: EngineProc_Tick;
	proc_render : EngineProc_Tick;
}
active_plugin : *EnginePlugin;

//@TODO macro attempt
// PLUGIN("game")
//PLUGIN :: () #expand {
//	decl :: #string DONE
//        editor_plugin := EnginePlugin.{
//			name = "editor",
//			proc_init 	= editor_init,
//			proc_deinit = editor_deinit,
//			proc_tick 	= editor_tick,
//			proc_render = editor_render,
//		};
//    DONE
//
//    #insert decl;
//}

WindowState :: struct {
	quit := false;
	wintype : Window_Type;
	width := 0;
	height := 0;
	center := Vector2.{};
	aspect := 1.0;
	camera : Camera;
}
window : WindowState;

// asset management
EnginePaths :: struct {
	exe : string;
	root : string;
	assets : string;
	textures : string;
	sound : string;
	shaders : string;
	config : string;
	levels : string;
	content : string;
	scripts : string; // prob needs to exist next to clip content
}
paths : EnginePaths;

Camera :: struct {
	using position := Vector2.{0,0};
	zoom := 1.0;
}

// tick updates
//@TODO move to WindowState
last_time:  float64;
fps_current : float = 0.;

// ui
//@TODO move to WindowState
hud_font : *Dynamic_Font;
hud_font_factor := 0.015; // scales the font height based on window size
hud_font_pixel_height := 0;
hud_current_theme: s32 = xx Default_Themes.Blood_Vampire;
hud_theme: Overall_Theme;
debug_ui_enabled := true; //@TODO probably clean this up

// Input
//@TODO move to Input struct
mouse_pos_window : Vector2;
input_mod_ctrl := false;
input_mod_alt := false;
input_mod_shift := false;
ui_hit_this_frame := false;
terminal_enabled := false;

// audio
//@TODO move to AudioState struct
mute := false;

// Colors
WHITE 		:: Vector4.{1,1,1,1};
GREY 		:: Vector4.{.5,.5,.5,1};
BLACK 		:: Vector4.{0,0,0,1};
RED 		:: Vector4.{1,0,0,1};
ORANGE 		:: Vector4.{1,.5,0,1};
GREEN 		:: Vector4.{0,1,0,1};
BLUE 		:: Vector4.{0,0,1,1};
MAGENTA 	:: Vector4.{1,0,1,1};
YELLOW 		:: Vector4.{1,1,0,1};
CYAN 		:: Vector4.{0,1,1,1};


engine_init :: (cfg : EngineConfig) {
	log("Initializing ENGINE core\n");

	config = cfg;
	paths.exe = get_path_of_running_executable();
	paths.root = path_strip_filename(paths.exe);
	paths.assets = join(paths.root, "assets");
	paths.textures = join(paths.assets, "/textures");
	paths.sound = join(paths.assets, "/sound");
	paths.config = join(paths.assets, "/config");
	paths.levels = join(paths.assets, "/levels");
	paths.shaders = join(paths.assets, "/shaders");
	paths.content = join(paths.assets, "/content");
	paths.scripts = join(paths.assets, "/scripts");

	//@TODO make these folders if they do not exist

	window = .{};
	window.wintype = create_window(window_name=cfg.window_title, 
		width=config.window_width, height=config.window_height,
		window_x = cfg.x, window_y = cfg.y);

	set_render_target(window.wintype);
	sound_player_init(.{update_from_a_thread = true});
	shader_init();
	assets_init();

	{ // GetRect initialization
		ui_init();
		proc := default_theme_procs[hud_current_theme];
	    hud_theme = proc();
	    set_default_theme(hud_theme);
	}
	
	window_resize(config.window_width, config.window_height);

	//@TODO put behind a runtime config, not sure what that default value needs to be
	if !config.vsync {
		wglSwapIntervalEXT(0);
	}

	register_commands();
	set_plugin(config.startup_plugin);

	while !window.quit {
		reset_temporary_storage();
	
		update_window_events();
		for event : events_this_frame {
			if event.type == .QUIT || is_input_pressed(.ESCAPE) {
	            window.quit = true;
	            break;
	        }
			getrect_handle_event(event);
	    }

		// window resizing
		for get_window_resizes() {
            update_window(it.window);
            if it.window == window.wintype {
            	window_resize(it.width, it.height);
            }
        }
    	update_mouse();

    	// ~~~ Time ~~~
		time := seconds_since_init();
    	dt := cast(float)(time - last_time);
    	DT_MAX : float : 0.15;
    	dt = clamp(dt, 0, DT_MAX);
    	last_time = time;
    	fps_current = 1 / dt;

    	// UI UPDATE - All UI rendering/polling needs to be handled after this point
    	ui_hit_this_frame = false;
		ui_per_frame_update(window.wintype, xx window.width, xx window.height, time);

	    // ~~~ Input (Engine Level) ~~~ 
	    input_mod_ctrl = is_input_down(.CTRL);
	    input_mod_alt = is_input_down(.ALT);
	    input_mod_shift = is_input_down(.SHIFT);

	    //@TODO softcode custom input into .ini maybe?
	    // global hotkey map. printable with terminal "hotkeys"
		if is_input_pressed(96 /*`*/)  	{ 
			terminal_enabled = !terminal_enabled;
			terminal_id += 1;
		}

		// ~~~ Tick ~~~
		// block input while the terminal is open
    	if !terminal_enabled {
    		active_plugin.proc_tick(dt);
    	}

		// ~~~ Rendering ~~~ 
		clear_render_target(config.bg_color.x, config.bg_color.y, config.bg_color.z, config.bg_color.w);
		active_plugin.proc_render(dt);

		debug_ui();
		terminal_rendering();
		swap_buffers(window.wintype);

    	Sound.update();

		//@TODO proper fps
		//https://github.com/QuattroMusic/6502-Simulator/blob/main/src/engine/core.jai#L49-L65
		if !config.fps_unlimitted {
			delay : s32 = cast(s32)((1.0 / config.fps_target) * 1000);
			sleep_milliseconds(delay);
		}
	}

	log("Teardown ENGINE core\n");
	sound_player_shutdown();
	active_plugin.proc_deinit();
	assets_reset();
}

debug_ui :: () {
	#if !DEVELOPER return;
	if !debug_ui_enabled return;

	debug_ui :: (line : s64, text : string) {
		ui_text_line(line, text, horizontal_anchor=.Right, color=RED);
	}
	
	debug_ui(1, "Engine UI");
	debug_ui(2, tprint("fps=%", formatFloat(fps_current, trailing_width=2)));
	debug_ui(3, tprint("width=%", window.width));
	debug_ui(4, tprint("height=%", window.height));
	debug_ui(5, tprint("aspect=%", window.aspect));
	debug_ui(6, tprint("camera=%", window.camera.position));
	debug_ui(7, tprint("zoom=%", window.camera.zoom));
	debug_ui(8, tprint("plugin=%", active_plugin.name));
}

set_plugin :: (plugin : string) {
	prev := active_plugin;
	for config.plugins {
		if plugin == it.name {
			active_plugin = *it;
			break;
		}
	}

	if prev != null {
		log("Plugin exiting from [%]\n", prev.name);
		prev.proc_deinit();
	}

	log("Plugin init [%]\n", active_plugin.name);
	load_configs(plugin);
	active_plugin.proc_init();
}

// ~~~~~~~ Input ~~~~~~~ 

//@TODO wrap our own button definitions around Key_Code
is_input_pressed :: (key : Key_Code, consume_input := false) -> bool {
	result := input_button_states[key] & .START != 0;

	if result && consume_input {
		input_button_states[key] &= ~.START;
	}

	return result;
}

is_input_down :: (key : Key_Code) -> bool {
	return input_button_states[key] & .DOWN != 0;
}

is_input_released :: (key : Key_Code) -> bool {
	return input_button_states[key] & .END != 0;
}

update_mouse :: (){
	x, y, success := get_mouse_pointer_position();
	if success {
		mouse_pos_window.x = cast(float)x;
		mouse_pos_window.y = cast(float)(window.height - y); // invery mouse y to start at bottom
	}
}

// ~~~~~~~ Window Management ~~~~~~~ 
window_resize :: (width : s64, height : s64) {
	if width == window.width && height == window.height { return; }

	window.width = width;
	window.height = height;
	window.center = Vector2.{window.width/2., window.height/2.};
	window_camera_center();

	aspect := window.width / cast(float)window.height;
	if aspect > config.aspect {
		window.aspect = window.height / cast(float)config.world_height;
	}
	else {
		window.aspect = window.width / cast(float)config.world_width;
	}

	// update ui data
	hud_font_pixel_height = cast(s64)(window.height * hud_font_factor);
	hud_font = get_font_at_size(paths.assets, config.font, hud_font_pixel_height);
    assert(hud_font != null);
}

window_camera_zoom :: (amount : float) {
	window.camera.zoom += amount;
	WINDOW_ZOOM_MAX :: 10.0;
	window.camera.zoom = clamp(window.camera.zoom, 0.1, WINDOW_ZOOM_MAX);
}

window_camera_center :: () {
	window.camera.position = window.center;
}

window_camera_move :: (pos : Vector2, scale_with_zoom := true) {
	dv := ifx scale_with_zoom then pos * window.camera.zoom else pos;
	window.camera.position += dv;
}

window_camera_zoom_reset :: () {
	window.camera.zoom = 1.;
}

scalar_to_window :: (value : float) -> float {
	return value * window.aspect * window.camera.zoom;
}

vec_to_window :: (window_pos : Vector2) -> Vector2 {
	result := window_pos;
	result.x = scalar_to_window(window_pos.x);
	result.y = scalar_to_window(window_pos.y);
	result.x += window.camera.x;
	result.y += window.camera.y;
	return result;
}

// ~~~~~~~ Math / Collision ~~~~~~~ 

Box :: struct {
	x : float = 0;
	y : float = 0;
	w : float = 0;
	h : float = 0;
}

AABB :: struct {
	lower : Vector2;
	upper : Vector2;
}

Collider :: struct {
	type := ColliderType.Inactive;
	shape := ColliderShape.Circle;
	size : Vector2;
	flags : ColliderFlags;
	enabled := true;
	asleep := false;

	//@TODO maybe store in global map so we don't need to set this for every collider
	is_a : ColliderMask;
	collides_with : ColliderMask;
}

ColliderType :: enum u8 {
	Inactive;
	Static;
	Dynamic;
	Kinematic;
	Trigger;
}

ColliderShape :: enum u8 {
	Circle;
	Box; //@TODO
}

ColliderMask :: enum_flags u8 {
	Pawn;
	Wall;
	Hero;
}

ColliderFlags :: enum_flags u8 {
	//Enabled; @TODO add these eventually
	//Asleep;
	Overlapping;
}

collider_reset :: (c : *Collider) {
	c.type = ColliderType.Inactive;
	c.shape = ColliderShape.Circle;
	c.size = Vector2.{0,0};
	c.enabled = true;
	c.asleep = false;
	c.is_a = 0;
	c.collides_with = 0;
}

is_overlap :: (apos : Vector2, a : *Collider, bpos : Vector2, b : *Collider) -> bool{
	if !b.enabled return false;
	if b.type == .Inactive return false;
	if a.is_a & b.collides_with == 0 return false;

	if a.shape == .Circle && b.shape == .Circle {
		return is_overlap_circle(apos, a.size.x, bpos, b.size.x);
	}

	if a.shape == .Box && b.shape == .Box {
		//@TODO
		//return is_overlap_aabb();
	}

	if a.shape == .Circle && b.shape == .Box {
		return is_overlap_circle_box(apos, a.size.x, bpos, b.size);
	}
	if b.shape == .Circle && a.shape == .Box {
		return is_overlap_circle_box(bpos, b.size.x, apos, a.size);
	}

	assert(false, "Unsupported combo, a=% b=%", a.shape, b.shape);
	return false;
}

is_in_circle :: (pos : Vector2, circle_center : Vector2, radius : float) -> bool {
	dist2 := distance_squared(pos, circle_center);
	return dist2 < (radius*radius);
}

is_overlap_circle :: (c0 : Vector2, r0 : float, c1 : Vector2, r1 : float) -> bool {
	dist := distance(c0, c1);
	return dist < (r0 + r1);
}

//@TODO
is_overlap_aabb :: (box0 : AABB, box1 : AABB) -> bool {
	return false;
}

is_overlap_circle_box :: (p0 : Vector2, r0 : float, p1 : Vector2, size1 : Vector2) -> bool{
	edge_x := clamp(p0.x, p1.x-size1.x/2., p1.x+size1.x/2.);
	edge_y := clamp(p0.y, p1.y-size1.y/2., p1.y+size1.y/2.);
	dx := p0.x - edge_x;
	dy := p0.y - edge_y;
	dist2 := dx*dx + dy*dy;
	return dist2 <= (r0*r0);
}

is_in_box :: (pos : Vector2, box : Box) -> bool {
	return pos.x > box.x-box.w/2. && pos.x < box.x+box.w/2.
		&& pos.y > box.y-box.h/2. && pos.y < box.y+box.h/2.;
}

get_box_intersection :: (a : Box, b : Box) -> bool, Box {
	xmin := max(a.x-a.w/2., b.x-b.w/2.);
	xmax := min(a.x+a.w/2., b.x+b.w/2.);
	ymin := max(a.y-a.h/2., b.y-b.h/2.);
	ymax := min(a.y+a.h/2., b.y+b.h/2.);

	if xmin < xmax && ymin < ymax {
		w := xmax-xmin;
		h := ymax-ymin;
		return true, Box.{xmin+w/2., ymin+h/2., w, h};
	}
	return false, Box.{};
}

linear_move :: (position : *Vector2, velocity : *Vector2, dt : float) {
    position.x += velocity.x * dt;
    position.y += velocity.y * dt;
}

is_nearly_zero :: (value : float) -> bool {
	return value < EPSILON && value > -EPSILON;
}

is_nearly_equal :: (a : float, b : float) -> bool {
	return abs(a-b) < EPSILON;
}

vec2 :: (v : Vector3) -> Vector2 {
	return Vector2.{v.x, v.y};
}

// ~~~~~~~ Strings ~~~~~~~ 

string_reset :: (str : *string) {
	if str.count free(str.data);
	str.count = 0;
}

is_valid :: (str : string) -> bool{
	return str.count > 0;
}


// ~~~ Graphics ~~~

ShaderSolid :: enum u32 {
	Color;
	ColorNoBlend;
	Smoke;
}

ShaderTexture :: enum u32 {
	Default;
	PalletTint;
}

shader_smoke := Shader.{
	filename = "smoke.glsl",
	alpha_blend = true,
};

shader_pallet_tint := Shader.{
	filename = "pallet_tint.glsl",
	alpha_blend = true,
};

shader_init :: () {
	log("Reloading shaders.");
	shader_load(*shader_smoke);
	shader_load(*shader_pallet_tint);

	//@TODO  remove the error log spam from the rendering loop
}

shader_load :: (shader : *Shader) {
	path := tprint("%/%", paths.shaders, shader.filename);
	buffer, success := read_entire_file(path);
	defer free(buffer);

	if !success {
		log_error("Failed to open %\n", path);
		return;
	}

	log("\tLoading shader [%]", path);
	string_reset(*shader.text);
	shader.text = sprint(buffer);
	shader.gl_handle   = get_shader_program(buffer);
}

set_shader :: (shader := ShaderSolid.Color) {
	if shader== {
		case .Color; 		set_shader_for_color(true);
		case .ColorNoBlend; set_shader_for_color(false);

		//@OPTIMIZE this smoke shader has HORRIBLE performance.
		// went from 900fps -> 200 fps 
		case .Smoke;
			if context.simp.current_shader != *shader_smoke {
		        immediate_set_shader(*shader_smoke);
		        set_projection();

			    t := cast(float32)seconds_since_init();
			    set_uniform(*shader_smoke, "time", t);
		    }
	}
}

set_shader :: (texture : *Texture, shader := ShaderTexture.Default) {
	assert(texture != null);
	if shader== {
		case .Default;
			assert(texture != null);
			set_shader_for_images(texture);

			//@MOD in Simp for sharp edges
			// Sim/backend/gl.jai, backend_set_texture(..)
			//glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
			//glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);

		case .PalletTint;
			//CheckInit();
			immediate_flush();
			if context.simp.current_shader != *shader_pallet_tint {
				immediate_set_shader(*shader_pallet_tint);
		        set_projection();
		    }

	        tx_loc_main := glGetUniformLocation(shader_pallet_tint.gl_handle, "u_diffuse_texture");

		    if tx_loc_main < 0 {
		        log_error("Unable to find 'diffuse_texture' in the current shader.");
		        return;
		    }

		    glActiveTexture(GL_TEXTURE0);
		    glBindTexture(GL_TEXTURE_2D, texture.gl_handle);  // Bind handle to slot 0.
		    glUniform1i(tx_loc_main, 0);

		    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
			glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);

	        tx_loc_pallet := glGetUniformLocation(shader_pallet_tint.gl_handle, "u_pallet");

		    if tx_loc_pallet < 0 {
		        log_error("Unable to find 'u_pallet' in the current shader.");
		        return;
		    }

		    pallet := asset_get("t_pallet", TextureAsset);
		    glActiveTexture(GL_TEXTURE0 + 1);
		    glBindTexture(GL_TEXTURE_2D, pallet.texture.gl_handle);
		    glUniform1i(tx_loc_pallet, 1);

		    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
			glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
	}
}

set_uniform :: (shader: *Shader, name: *u8, value : float) {
    loc := glGetUniformLocation(shader.gl_handle, name);
    if loc >= 0  glUniform1f(loc, value);
}

set_attribute :: (shader: *Shader, name: *u8, value : Vector4) {
    loc := glGetAttribLocation(shader.gl_handle, name);
    if loc >= 0  glUniform4f(loc, value.x, value.y, value.z, value.w);
}

draw_square :: (pos_window : Vector2, size : Vector2, color : Vector4, type := ShaderSolid.Color) {
	set_shader(type);
    h := Vector2.{size.x * .5, 0};
    v := Vector2.{0, size.y * .5};
	p0 := pos_window - h - v;
    p1 := pos_window + h - v;
    p2 := pos_window + h + v;
    p3 := pos_window - h + v;
    immediate_quad(p0, p1, p2, p3, color);
}

draw_square :: (box : Box, color : Vector4, type := ShaderSolid.Color) {
	draw_square(Vector2.{box.x, box.y}, Vector2.{box.w, box.h}, color, type);
}

draw_box :: (box : Box, color : Vector4, thickness := 2.) {
	t := thickness;
	draw_square(.{box.x + box.w/2, box.y}, .{t, box.h}, color);
	draw_square(.{box.x - box.w/2, box.y}, .{t, box.h}, color);
	draw_square(.{box.x, box.y+box.h/2}, .{box.w, t}, color);
	draw_square(.{box.x, box.y-box.h/2}, .{box.w, t}, color);
}

draw_rect :: (r : Rect, color : Vector4) {
	draw_square(.{r.x+r.w/2.,r.y+r.h/2.}, .{r.w, r.h}, color);
}

// mostly copied from GetRect/color_picker.jai, draw_hsv_circle()
draw_circle :: (center_window : Vector2, radius_outer : float, radius_inner : float = 0, color : Vector4,
		percent_begin := 0.) 
{
	set_shader();
	NUM_SEGMENTS :: 16;
	last_p0, last_p1: Vector2 = ---;

	for i: 0..NUM_SEGMENTS - 1 {
        t := i / cast(float)(NUM_SEGMENTS - 1);

        // start from 12 oclock
        radians := TAU * (t+.25);
        dir := Vector2.{cos(radians), sin(radians)};

        p0 := center_window + dir * radius_outer;
        p1 := center_window + dir * radius_inner;

        // omit percentage of the circle
        if (i != 0 && t > percent_begin) {
        	immediate_triangle(to_vec3(last_p0), to_vec3(last_p1), to_vec3(p1), color, color, color);
            immediate_triangle(to_vec3(last_p0), to_vec3(p1), to_vec3(p0), color, color, color);
        }

        last_p0 = p0;
        last_p1 = p1;
    }
}

draw_collider :: (collider : *Collider, window_pos : Vector2, win_size : Vector2) {
	c := BLUE;
	if collider.type == {
		case .Dynamic; c = MAGENTA;
		case .Trigger; c = YELLOW;
		case .Inactive; c= WHITE;
	}
	if !collider.enabled c = RED;

	p := window_pos;
	if collider.shape== {
		case .Circle; {
			r := win_size.x;
			draw_circle(p, radius_outer=r, radius_inner=r-2, color=c);
		}
		case .Box; {
			box := Box.{p.x, p.y, win_size.x, win_size.y};
			draw_box(box, c);
		}
	}
}

draw_texture :: (texture : *Texture, window_pos : Vector2, scale := Vector2.{1,1}, outline := false, shader := ShaderTexture.Default, tint := WHITE) {
	width := texture.width * scale.x;
	height := texture.height * scale.y;

	if outline {
		draw_box(.{window_pos.x, window_pos.y, width, height}, RED);
	}

	h := Vector2.{width*.5, 0};
    v := Vector2.{0, height*.5};
	p0 := window_pos - h - v;
    p1 := window_pos + h - v;
    p2 := window_pos + h + v;
    p3 := window_pos - h + v;
	set_shader(texture, shader);
    immediate_quad(p0, p1, p2, p3, tint);
}

draw_texture :: (guid : string, window_pos : Vector2, scale := Vector2.{1,1}, outline := false, shader := ShaderTexture.Default, tint := WHITE) {
	tasset := asset_get(guid, TextureAsset);
	draw_texture(*tasset.texture, window_pos, scale, outline, shader, tint);
}

draw_sprite :: (sprite : *Sprite, window_pos : Vector2, scale := Vector2.{1,1}, tint:= WHITE, use_window_scale := true) {
	if !has_flag(sprite, .Initialized | .Visible) return;

	tasset := asset_get(sprite.texture_guid, TextureAsset);
	set_shader(*tasset.texture, sprite.shader_type);
    
    texW := tasset.texture.width;
    texH := tasset.texture.height;

    frame := sprite.frames[sprite.frame_current];
    subX : float = frame.coords.x;
    subY : float = frame.coords.y;
    subW : float = frame.coords.w;
    subH : float = frame.coords.h;

    uv0x := Vector2.{subX / texW, subY / texH};
    uv1x := Vector2.{(subX+subW) / texW, subY / texH };
    uv2x := Vector2.{(subX+subW) / texW, (subY+subH) / texH};
    uv3x := Vector2.{subX / texW, (subY+subH) / texH};

    ws := ifx use_window_scale then window.aspect else 1.;
    //@TODO window.camera.zoom might be incorrect 
    h := Vector2.{frame.coords.w * .5 * ws * scale.x * window.camera.zoom, 0};
    v := Vector2.{0, frame.coords.h * .5 * ws * scale.y * window.camera.zoom};

    if sprite.default_flip_x	h *= -1;
    if has_flag(sprite, .FlipX)	h *= -1;
    if sprite.default_flip_y	v *= -1;
    if has_flag(sprite, .FlipY)	v *= -1;

	p0 := window_pos - h - v + sprite.offset;
    p1 := window_pos + h - v + sprite.offset;
    p2 := window_pos + h + v + sprite.offset;
    p3 := window_pos - h + v + sprite.offset;

    color := sprite.tint * sprite.tint_mult * tint;
    immediate_quad(p0, p1, p2, p3, color, uv0=uv0x, uv1=uv1x, uv2=uv2x, uv3=uv3x);
}

// ~~~ Pooling ~~~
// Memory management, we pool everything in with statically defined arrays.
//
//@TODO we need to come back and bulletproof add/removal
// there was a bug where items weren't removed.
// It ended up being a missing is_valid(..) but it still looked like there could be a general issue.
// Let's not forget and wait until a version gets shipped to real users to find out.

Pool :: struct (T : Type, size : s64) {
	values : [size] T;
	occupied : [size] bool;
	head := 0; //@TODO prob remove, always keep this head at 0
	tail := 0;
}

pool_reset :: (using pool : *Pool) {
	tail = 0;
	for occupied occupied[it_index] = false;
	for values values[it_index] = .{};
}

// fast alloc, O(1) (best case) well sort of, we still do a (probably) unnecessary loop
pool_alloc :: (using pool : *Pool) -> *pool.T {
	first_pass := true;
	while tail < occupied.count {
		if occupied[tail] {
			tail += 1;

			// try scanning from the beginning once before failing
			if tail == occupied.count {
				if first_pass{
					first_pass = false;
					tail = head;
				}
				else {
					break;
				}
			}

			continue;
		}
		assert(tail < occupied.count); //ran out of memory, not sure how we want to handle this
		occupied[tail] = true;
		return *values[tail];
	}
	assert(false, "%", pool.T); // failed to alloc mem
	return null;
}

// Slow, linear lookup O(n)
pool_remove :: (pool : *Pool, value : *pool.T) {
	for pool {
		if it == value {
			pool.values[it_index] = .{};
			pool.occupied[it_index] = false;
			return;
		}
	}
	assert(false, "%", pool.T); // value not found
}

for_expansion :: (pool : *Pool, body : Code, flags : For_Flags) #expand {
	for idx : 0..pool.values.count-1 {
		if !pool.occupied[idx] continue;

		value := *pool.values[idx];
		if !is_valid(value) continue;

		`it := value;
		`it_index := idx;

		#insert body;
	}
}

// ~~~~~~~ Asset Management ~~~~~~~ 

ASSET_EXT :: "clip";
POOL_SIZE_TEXTURES :: 1024;
POOL_SIZE_SPRITES :: 1024;
POOL_SIZE_SOUNDS :: 1024;
POOL_SIZE_CLIPS :: 1024;

MAX_ASSETS :: POOL_SIZE_TEXTURES
	+ POOL_SIZE_SPRITES
	+ POOL_SIZE_SOUNDS
	+ POOL_SIZE_CLIPS;

ENTITY_POOL_SIZE :: 256;

AssetManager :: struct {
	table : Table(string, *Asset);

	textures_v2 : Pool(TextureAsset, POOL_SIZE_TEXTURES);

	//@TODO nuke
	sprites : Pool(Sprite, POOL_SIZE_SPRITES);
	sounds : Pool(SoundAsset, POOL_SIZE_SOUNDS);

	clips : Pool(Clip, POOL_SIZE_CLIPS);

	//@TODO not sure if we want this here but it's a global pool.
	// keeping it with the other similar ones
	// 
	//@TODO this probably belongs to the app context that wants to display a clip
	// ex editor, or player, or library preview
	entity : Pool(Entity, ENTITY_POOL_SIZE);
}
assets : AssetManager;

Asset :: struct {
	type : string; //@TODO convert to enum
	version : s64;
	guid : string;
}

is_valid :: (asset : *Asset) -> bool {
	return is_valid(asset.guid);
}

asset_reset :: (asset : *Asset) {
	assert(asset != null);
	string_reset(*asset.type);
	string_reset(*asset.guid);
}

assets_init :: () {
	path := paths.content;
	log("Loading ALL available % files | dir=%\n", ASSET_EXT, path);

	init(*assets.table, MAX_ASSETS);

	// Find all valid .jasset files and load them
	files := file_list(path);
	for files {
		p := parse_path(it);
		assert(p.words.count > 0);
		filename := p.words[p.words.count-1];

		if contains(filename, ASSET_EXT) 	asset_load(filename);
	}

	// assets loaded, time to resolve intra-asset dependencies
	for assets.sprites {
		sprite_rebuild(it);
	}
}

assets_reset :: () {
	log("-- Resetting Asset Management\n");

	tilemaps_deinit();
	table_reset(*assets.table);

	pool_reset(*assets.textures_v2);
	pool_reset(*assets.sprites);
	pool_reset(*assets.sounds);
	pool_reset(*assets.clips);
	pool_reset(*assets.entity);
}

asset_get :: (guid : string) -> *Asset {
	success, result := table_find_new(*assets.table, guid);
	assert(success, "GUID not found: %", guid);
	return result;
}

//@TODO is it cleaner/better to not declare this generic function and just have the one variant
// with (guid : string, $T : Type) as the signature?
asset_get :: (guid : string, $T : Type) -> *T {
	return cast(*T)asset_get(guid);
}

asset_exists :: (guid : string) -> bool {
	return table_contains(*assets.table, guid);
}

asset_register :: (guid : string, asset : *Asset)  {
	assert(asset != null);

	if asset_exists(guid) {
		log_error("Attempting to re-register an assert. GUID=%\n", guid);
		return;
	}

	asset.guid = guid;
	table_set(*assets.table, guid, asset);
}

asset_rename :: (asset : *Asset, name : string) {
	//@TODO
	assert(false);
}

asset_parse_line :: (line : string) -> (valid: bool, key: string, value: string) {
	success, left, right := split_from_left(line, "=");
	return success, left, right;
}

//@TOOD generalize this type for base Asset struct
asset_save_pre :: (asset : *Asset) -> String_Builder {
	builder: String_Builder;
	init_string_builder(*builder);

	print_to_builder(*builder, "type=%\n", asset.type);
	print_to_builder(*builder, "version=%\n", asset.version);

	//@TODO get rid of this idea, its unnecessary
	print_to_builder(*builder, "end\n", asset.version); // ending Asset section

	return builder;
}

asset_write :: (asset : *Asset, builder : *String_Builder) {
	path := tprint("%/%.%", paths.content, asset.guid, ASSET_EXT);
	write_entire_file(path, builder);
	log("Saved guid=% to %\n", asset.guid, path);
	reset(builder);
}

// Load file into asset manager memory.
asset_load :: (filename : string) -> *Asset{
	found, guid, ext := split_from_left(filename, ".");
	assert(found);

	if asset_exists(guid) {
		log("GUID:% found, resetting the asset and reloading\n", guid);
		old := asset_get(guid, Clip); //@TODO weird hardcoding of type
		asset_reset(old);
	}

	path := tprint("%/%", paths.content, filename);
	text, success := read_entire_file(path);
	defer string_reset(*text);

	if !success || text.count == 0 {
		log_error("Failed to load asset: %\n", path);
		return null;
	}
	
	asset : Asset;
	asset.guid = sprint(guid);

	// parse file data
	lines := split(text, "\n");
	while lines.count > 0 {
		line := lines[0];
		array_ordered_remove_by_index(*lines, 0);

		if line.count == 0 continue;
		if line == "end" break;

		valid, key, value := asset_parse_line(line);
		assert(valid, "line=%", line);

		if key == "type" 		asset.type = value;
		if key == "version"		asset.version = string_to_int(value);
	}

	//@TODO generalize this type branch
	if asset.type == "Texture"  return asset_load_texture(*asset, lines);
	if asset.type == "Clip"  	return asset_load_clip(*asset, lines);

	//@TODO if asset.type == "Sprite"  	return sprite_load(*asset, lines);

	assert(false, "unsuported type % ", filename);
	return null;
}

// ~~~~~~~ Asset - Textures (Ref) ~~~~~~~ 
// Holds a path to a source image file.
TextureAsset :: struct {
	#as using asset : Asset;

	// Asset data
	type = "Texture"; //@TODO const declare this?
	version = 1;

	// TextureAsset data
	relative_path_to_src : string;

	// Runtime data
	texture : Texture;
}

asset_save :: (asset : *TextureAsset) {
	builder := asset_save_pre(asset);
	print_to_builder(*builder, "relative_path_to_src=%\n", asset.relative_path_to_src);
	asset_write(asset, *builder);
}

asset_load_texture :: (using asset : *Asset, lines : []string) -> *TextureAsset {
	assert(lines.count > 0);

	tasset := pool_alloc(*assets.textures_v2);
	asset_register(guid, tasset);

	if version != tasset.version {
		log("version mismatch, texture=v% but found v%\n", tasset.version, version);
		return tasset;
	}

	for lines {
		if it.count == 0 continue;

		valid, key, value := asset_parse_line(it);
		assert(valid, "key=% value=%", key, value);

		if key == "relative_path_to_src"	tasset.relative_path_to_src = sprint(value);
	}

	path := tprint("%/%", paths.textures, tasset.relative_path_to_src);
	texture_load_from_file(*tasset.texture, path);

	return tasset;
}

// ~~~~~~~ Sprites ~~~~~~~ 

//@TODO nuke
Sprite :: struct {
	#as using asset : Asset;

	// Asset data
	type = "Sprite"; //@TODO const declare this?
	version = 1;

	// Sprite Asset Data
	texture_guid : string; 	// serialized, should be a T_* string
	frame_count := 1;
	frame_size : Vector2;
	play_length : float = 1.;
	loop := true;
	default_flip_x := false;
	default_flip_y := false;
	offset : Vector2; // window_space
	tint := WHITE;
	shader_type := ShaderTexture.Default;

	// Runtime values
	flags := SpriteFlags.None;
	frames : [..] SpriteFrame;
	frame_current := 0;
	play_position : float = 0.;
	play_rate : float = 1.;
	tint_mult := WHITE; //@TODO come back to this to make sure we're setting the right value
}

SpriteFrame :: struct {
	index := 0;
	coords : Box;
	play_length : float = 0;
	play_start : float = 0;
}

SpriteFlags :: enum_flags u32{
	None 		:: 0;
	Initialized :: 1;
	Playing 	:: 1 << 1;
	Visible 	:: 1 << 2;
	FlipX 		:: 1 << 3;
	FlipY 		:: 1 << 4;
}

has_flag :: (sprite : *Sprite, flag : SpriteFlags) -> bool {
	return sprite.flags & flag != SpriteFlags.None;
}

_OLD_SPRITE_EXT :: "sasset";

sprite_alloc :: () -> *Sprite {
	return pool_alloc(*assets.sprites);
}

sprite_free :: (sprite : *Sprite) {

	//@TODO dunno if we need this
	//sprite.flags &= ~.Initialized;
	//sprite.initialized = false;

	pool_remove(*assets.sprites, sprite);
}

is_valid :: (sprite : *Sprite) -> bool {
	return has_flag(sprite, .Initialized);
}

//@TODO sprites
//_OLD_get_sprite :: (guid : string) -> *Sprite {
//	success, result := table_find_new(*assets.sprite_table, guid);
//	assert(success, "%", guid);
//	return result;
//}

//_OLD_sprite_save :: (asset : *Sprite) {
//	builder: String_Builder;
//	init_string_builder(*builder);
//
//	ver := asset.VERSION;
//	append(*builder, cast(*u8)*ver, size_of(s64));
//	append(*builder, cast(*u8)*asset.frame_count, size_of(s64));
//	append(*builder, cast(*u8)*asset.frame_size, size_of(Vector2));
//	append(*builder, cast(*u8)*asset.play_length, size_of(float));
//	append(*builder, cast(*u8)*asset.offset, size_of(Vector2));
//	append(*builder, cast(*u8)*asset.tint, size_of(Vector4));
//	append(*builder, cast(*u8)*asset.loop, size_of(u8));
//	append(*builder, cast(*u8)*asset.default_flip_x, size_of(u8));
//	append(*builder, cast(*u8)*asset.default_flip_y, size_of(u8));
//	append(*builder, cast(*u8)*asset.shader_type, size_of(u32));
//
//	name_len := cast(*u8)*asset.guid.count;
//	append(*builder, name_len, size_of(s64));
//	append(*builder, asset.guid);
//
//	src_len := cast(*u8)*asset.texture_guid.count;
//	append(*builder, src_len, size_of(s64));
//	append(*builder, asset.texture_guid);
//
//	// write the final file
//	path := tprint("%/%.%", paths.assets, asset.guid, SPRITE_EXT);
//	write_entire_file(path, *builder);
//	reset(*builder);
//	log("Saved %\n", path);
//
//	if !table_contains(*assets.sprite_table, asset.guid) {
//		log("\tSprite table, initial update, %", asset.guid);
//		table_set(*assets.sprite_table, asset.guid, asset);
//	}
//}

//_OLD_sprite_load :: (filename : string) -> *Sprite {
//	path := tprint("%/%", paths.assets, filename);
//	buffer, success := read_entire_file(path);
//
//	if !success {
//		log_error("Failed to load asset: %\n", path);
//		return null;
//	}
//
//	spr := sprite_alloc();
//
//	// version migration
//	VERSION := 0;
//	consume_u8_and_length(*buffer, cast(*u8)*VERSION, size_of(s64));
//	
//	// version mismatch, migrate our sprite
//	if VERSION != spr.VERSION {
//		if VERSION == 1 {
//			//sprite_load_migration_v1_to_v2(spr, buffer);
//			return spr;
//		}
//		assert(false, "Failed to migrate version=%", spr.VERSION);
//		return null;
//	}
//
//	assert(VERSION == spr.VERSION, "ver=%", VERSION);
//	consume_u8_and_length(*buffer, cast(*u8)*spr.frame_count, size_of(s64));
//	consume_u8_and_length(*buffer, cast(*u8)*spr.frame_size, size_of(Vector2));
//	consume_u8_and_length(*buffer, cast(*u8)*spr.play_length, size_of(float));
//	consume_u8_and_length(*buffer, cast(*u8)*spr.offset, size_of(Vector2));
//	consume_u8_and_length(*buffer, cast(*u8)*spr.tint, size_of(Vector4));
//	consume_u8_and_length(*buffer, cast(*u8)*spr.loop, size_of(u8));
//	consume_u8_and_length(*buffer, cast(*u8)*spr.default_flip_x, size_of(u8));
//	consume_u8_and_length(*buffer, cast(*u8)*spr.default_flip_y, size_of(u8));
//	consume_u8_and_length(*buffer, cast(*u8)*spr.shader_type, size_of(u32));
//	
//	// guid
//	guid_len := 0;
//	consume_u8_and_length(*buffer, cast(*u8)*guid_len, size_of(s64));
//	spr.guid = alloc_string(guid_len);
//	consume_u8_and_length(*buffer, spr.guid.data, guid_len);
//
//	//@TODO we aren't using this, we just define the path up there in sprite_save(..)
//	spr.path = sprint("%/%.%", paths.assets, spr.guid, SPRITE_EXT);
//	
//	// texture source
//	src_len := 0;
//	consume_u8_and_length(*buffer, cast(*u8)*src_len, size_of(s64));
//	spr.texture_guid = alloc_string(src_len);
//	consume_u8_and_length(*buffer, spr.texture_guid.data, src_len);
//
//	assert(!table_contains(*assets.sprite_table, spr.guid), "%", spr.guid);
//	table_set(*assets.sprite_table, spr.guid, spr);
//
//	return spr;
//}


// set the raw texture pointer, recreate our frame array
sprite_rebuild :: (sprite : *Sprite) {
	// initialize frames once we have a valid texture
	if sprite.frames.count > 0 {
		array_reset(*sprite.frames);
	}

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

	sprite.flags |= .Initialized;
}

sprite_set_frame_count :: (sprite: *Sprite, frame_count : s64) {
	sprite.frame_count = frame_count;
	sprite_rebuild(sprite);
}

sprite_set_frame_width :: (sprite: *Sprite, width : float) {
	sprite.frame_size.x = width;
	sprite_rebuild(sprite);
}

sprite_set_frame_height :: (sprite: *Sprite, height : float) {
	sprite.frame_size.y = height;
	sprite_rebuild(sprite);
}

sprite_set_play_length :: (sprite : *Sprite, length : float) {
	sprite.play_length = length;
	sprite_rebuild(sprite);
}

sprite_step :: (sprite : *Sprite) {
	if !has_flag(sprite, .Initialized) return;

	if sprite.frame_current+1 >= sprite.frames.count {
		if sprite.loop {
			sprite_reset(sprite);
		}
		else {
			sprite.flags &= ~.Playing;
		}
		return;
	}
	sprite.frame_current += 1;
}

sprite_tick :: (sprite : *Sprite, dt : float) {
	if !has_flag(sprite, .Initialized | .Playing) return;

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
	sprite.flags |= .Playing;
	sprite.play_rate = play_rate;
}

sprite_pause :: (sprite : *Sprite) {
	sprite.flags &= ~.Playing;
}

sprite_resume :: (sprite : *Sprite) {
	sprite.flags |= .Playing;
}


// ~~ Sound ~~

SoundAsset :: struct {
	VERSION :: 1;
	guid : string;
	path : string; //relative path of this asset
	source_path : string; //path to source .wav this asset wraps
	sound : Sound_Data;
}

SOUNDS_EXT :: "sfxasset";

is_valid :: (sfx : *SoundAsset) -> bool {
	return is_valid(sfx.guid);
}

sound_alloc :: () -> *SoundAsset {
	return pool_alloc(*assets.sounds);
}

sound_save :: (sfx : *SoundAsset) {
	builder: String_Builder;
	init_string_builder(*builder);

	ver := sfx.VERSION;
	append(*builder, cast(*u8)*ver, size_of(s64));

	guid_len := cast(*u8)*sfx.guid.count;
	append(*builder, guid_len, size_of(s64));
	append(*builder, sfx.guid);

	src_len := cast(*u8)*sfx.source_path.count;
	append(*builder, src_len, size_of(s64));
	append(*builder, sfx.source_path);

	path := tprint("%/%.%", paths.assets, sfx.guid, SOUNDS_EXT);
	write_entire_file(path, *builder);
	reset(*builder);
	log("Saved %\n", path);

//@TODO
	//if !table_contains(*assets.sounds_table, sfx.guid) {
	//	log("\tSFX table, initial update, %", sfx.guid);
	//	table_set(*assets.sounds_table, sfx.guid, sfx);
	//}
}

sound_load :: (filename : string) -> *SoundAsset{
	path := tprint("%/%", paths.assets, filename);
	buffer, success := read_entire_file(path);

	if !success {
		log_error("Failed to load asset: %\n", path);
		return null;
	}

	sfx := sound_alloc();

	// version
	VERSION := 0;
	consume_u8_and_length(*buffer, cast(*u8)*VERSION, size_of(s64));
	assert(VERSION == sfx.VERSION, "ver=%", VERSION);

	// guid
	guid_len := 0;
	consume_u8_and_length(*buffer, cast(*u8)*guid_len, size_of(s64));
	sfx.guid = alloc_string(guid_len);
	consume_u8_and_length(*buffer, sfx.guid.data, guid_len);
	
	// texture source
	src_len := 0;
	consume_u8_and_length(*buffer, cast(*u8)*src_len, size_of(s64));
	sfx.source_path = alloc_string(src_len);
	consume_u8_and_length(*buffer, sfx.source_path.data, src_len);

	sound_resolve(sfx);

	//@TODO leak?
	//sfx.path = sprint("%/%.%", paths.assets, sfx.guid, TEXTURE_EXT);

	//@TODO
	//assert(!table_contains(*assets.sounds_table, sfx.guid), "%", sfx.guid);
	//table_set(*assets.sounds_table, sfx.guid, sfx);

	return sfx;
}

load_raw_sound :: (name: string) -> Sound_Data {
    path := tprint("%/%", paths.sound, name);
    return load_audio_file(path);
}

sound_resolve :: (sfx : *SoundAsset) {
	sfx.sound = load_raw_sound(sfx.source_path);
	assert(sfx.sound.loaded, "Sound data was not loaded, path=%", sfx.path);
}

sound_set_guid :: (sfx : *SoundAsset, guid : string) {
	string_reset(*sfx.guid);
	sfx.guid = sprint(guid);
	string_reset(*sfx.path);
	sfx.path = sprint("%/%.%", paths.assets, guid, SOUNDS_EXT);
}

get_sound :: (guid : string) -> *SoundAsset {
	return null;

	//@TODO reimplement
	//success, result := table_find_new(*assets.sounds_table, guid);
	//assert(success, "%", guid);
	//assert(result != null);
	//return result;
}

//@TODO introduce mod/pitch editting at the asset level
// sfx := play_sound("SFX_pickup");
// 	if sfx {
// 		sfx.user_volume_scale = random_get_within_range(0.15, 0.2);
// 		sfx.rate_scale = random_get_within_range(0.7, 0.8); 
// 	}
play_sound :: (guid : string) -> *Sound_Stream {
	sfx := get_sound(guid);
	return play_sound(sfx);
}

play_sound :: (sfx : *SoundAsset) -> *Sound_Stream {
	return play_sound(*sfx.sound);
}

//@TODO need play_sound_random(pitch_min, pitch_max, vol_min, vol_max)
play_sound :: (data: *Sound_Data, category := Sound_Category.GENERAL_SFX) -> *Sound_Stream 
{
	assert(data.loaded, "Sound data was not loaded");
    stream := Sound.make_stream(data, category);
    start_playing(stream);
    return stream;
}

//@TODO disabled
//music_stream : *Sound_Stream; //@TODO reimplment, disabled for now
//play_music :: (data: *Sound_Data) {
//	assert(music_stream == null);
//	music_stream = Sound.make_stream(data, .MUSIC);
//	set_repeating(music_stream, true);
//    music_stream.user_volume_scale *= 0.15;
//    start_playing(music_stream);
//}

toggle_mute :: () {
	if mute {
		log("~~~ Sound UNMUTED ~~~\n");
		mute = false;
		set_master_volume(1);
	}
	else {
		log("~~~ Game MUTED ~~~\n");
		mute = true;
		set_master_volume(0);
	}
}

// ~~~ UI ~~~

update_ui_hit :: (r : *Rect) {
	ui_hit_this_frame |= is_inside(mouse_pos_window.x, mouse_pos_window.y, r);
}

// assumes r.h is our line height
ui_line :: (r : *Rect, line : s64, direction := 1) -> s64 {
	r.y += r.h * direction;
	return line+1;
}

Layout :: struct {
	root : Rect;
}

//@TODO
//HorizontalLayout :: struct {}
//GridLayout :: struct {}

VerticalLayout :: struct {
	#as using layout : Layout;
	line := 0;
	direction := VerticalGrowDirection.Up;
}

VerticalGrowDirection :: enum {
	Down; //@TODO need to get this working, based on pivot values
	Up;
}

ui_line :: (layout : *VerticalLayout) {
	dir := ifx layout.direction == .Up then 1 else -1;
	layout.line = ui_line(*layout.root, layout.line, dir);
}

ui_next :: (layout : *VerticalLayout) -> Rect {
	ui_line(layout);
	return layout.root; // root get's modified by ui_line(..)
}

ui_label :: (layout : *VerticalLayout, fmt : string, args : .. Any) {
	r := ui_next(layout);
	txt := tprint(fmt, ..args);
	//@TODO scuffed that we're doign this here but I'm lazy
	hud_theme.label_theme.alignment = Text_Alignment.Left;
	label(r, txt, *hud_theme.label_theme);
}

ui_label :: (r : Rect, fmt : string, args : .. Any) {
	txt := tprint(fmt, args);
	//@TODO scuffed that we're doign this here but I'm lazy
	hud_theme.label_theme.alignment = Text_Alignment.Left;
	label(r, txt, *hud_theme.label_theme);
}

GridLayout :: struct {
	#as using vert_layout : VerticalLayout;

	// represent some normalized % of width 
	// Ex. [ 0.5, 0.5, 1 ] -> 25% | 25% | 50%
	columns : []float;
	column_pct : [..]float; 
	column_rects : [..] Rect;
}

ui_grid_init :: (using lo : *GridLayout) {
	// calc normalized col percents
	total := 0.;
	for columns { total += it; }
	for columns { array_add(*column_pct, it / total); }

	// calc column rects
	xoffset := 0.;
	for column_pct {
		r : = Rect.{root.x+xoffset, root.y, root.w*it, root.h};
		array_add(*column_rects, r);
		xoffset += r.w;
	}
}

ui_grid_deinit :: (using lo : *GridLayout) {
	array_reset(*column_pct);
	array_reset(*column_rects);
}

ui_col :: (layout : *GridLayout, col := 0) -> Rect {
	assert(col >= 0 && col < layout.column_rects.count);
	r := layout.column_rects[col];
	r.y = r.h + r.h*layout.line;
	return r;
}

UIAnchor :: enum {
	Left;
	Right;
	Center;
}

ui_text_line :: (line : s64, format_string : string, args: .. Any, horizontal_anchor : UIAnchor = .Left, color : Vector4 = WHITE) {
	text := tprint(format_string, ..args);
	text_width := prepare_text(hud_font, text);

	text_x:= 0;
	if horizontal_anchor == {
		case .Left; 	text_x = 0;
		case .Right; 	text_x = window.width - text_width;
		case .Center; 	text_x = (window.width - text_width)/2;
	}
	

    text_y := window.height - hud_font.character_height * line;
    draw_prepared_text(hud_font, text_x, text_y, color);
}

// ~~~~ Grids ~~~~

// Take from how_to/730_for_expansions
Grid :: struct (count_x: s64, count_y: s64, T: Type) {
    NUM_CELLS :: count_x*count_y;
    occupied : [NUM_CELLS] bool;
    values :   [NUM_CELLS] T;
}

grid_set :: (grid: *Grid, x: s64, y: s64, value: grid.T) {
    assert((x >= 0) && (x < grid.count_x));
    assert((y >= 0) && (y < grid.count_y));

    index := y*grid.count_x + x;
    grid.occupied[index] = true;
    grid.values[index] = value;
}

grid_remove :: (grid: *Grid, x: s64, y: s64) {
	assert((x >= 0) && (x < grid.count_x));
    assert((y >= 0) && (y < grid.count_y));

    index := y*grid.count_x + x;
    grid.occupied[index] = false;
    grid.values[index] = .{};
}

grid_get :: (grid : *Grid, x : s64, y : s64) -> grid.T {
	assert((x >= 0) && (x < grid.count_x));
    assert((y >= 0) && (y < grid.count_y));

    index := y*grid.count_x + x;
    return grid.values[index];
}

grid_occupied :: (grid : *Grid, x : s64, y : s64) -> bool {
	if x < 0 || x >= grid.count_x return false;
	if y < 0 || y >= grid.count_y return false;

    index := y*grid.count_x + x;
    return grid.occupied[index];
}

Coordinates :: struct {
    x, y: s64;
}

for_expansion :: (grid: Grid, body: Code, flags: For_Flags) #expand {
    for y: 0..grid.count_y-1 {
        for x: 0..grid.count_x-1 {
            index := y*grid.count_x + x;
            if !grid.occupied[index] continue;

            `it := grid.values[index];
            
            `it_index: Coordinates;  // Let's make a new type to provide as it_index.
            it_index.x = x;
            it_index.y = y;

            #insert body;
        }
    }
}

GridDirection :: enum_flags u8 {
	None 	:: 0;
	North 	:: 1;
	East 	:: 1<<1;
	South 	:: 1<<2;
	West 	:: 1<<3;
}

has_neighbor :: (grid : *Grid, x : s64, y : s64, direction : GridDirection) -> bool {
	result := true;
	if direction & .North 	{ result &= grid_occupied(grid, x, y+1); }
	if direction & .East 	{ result &= grid_occupied(grid, x+1, y); }
	if direction & .South 	{ result &= grid_occupied(grid, x, y-1); }
	if direction & .West 	{ result &= grid_occupied(grid, x-1, y); }
	return result;
}


// TileGrid layout of indices, represents the object that exists in the world
// id is mapped to a unique Tilemap
// index is looked up in a TileMap, Tilemap translates index to tex slice
TileGrid :: struct () {
	layers : [..] TileGridLayer;
	position : Vector2; // world position origin
	CELL_SIZE :: 32.0;
}

TileGridLayer :: struct {
	grid : Grid(MAX_TILEGRID_CELLS, MAX_TILEGRID_CELLS, TileGridEntry);
	name : string;
	flags : TileGridLayerFlags = 0;
}

TileGridEntry :: struct {
	id := 0; 			// tilemap id
	slice : u8 = 0; 	//[0-15] dependent on neighbors, determines slice of tilemap to draw
}

TileGridLayerFlags :: enum_flags u8 {
	Hidden :: 1;
}

TileMap :: struct {
	texture_guid : string;
	id := 0;
}

MAX_TILEGRID_CELLS :: 128;
MAX_TILEMAPS :: 32;
tilemaps : Table(s64, TileMap);

//@TODO nuke
//tilemaps_init :: () {
//	init(*tilemaps, MAX_TILEMAPS);
//
//	// hard assign these to IDs for serialization
//	tilemaps_add("T_tm_grid", 1);
//	tilemaps_add("T_tm_grass", 2);
//	tilemaps_add("T_tm_brick", 3);
//	tilemaps_add("T_tm_brick2", 4);
//}

tilemaps_deinit :: () {
	for tilemaps {
		string_reset(*it.texture_guid);
	}
	deinit(*tilemaps);
}

tilemaps_add :: (texture_guid : string, id : s64) -> *TileMap {
	assert(is_valid(texture_guid));
	assert(!table_contains(*tilemaps, id), "id=%", id);
	tm := TileMap.{ 
		sprint(texture_guid), 
		id,
	};
	result := table_add(*tilemaps, id, tm);
	assert(result != null, "Texture GUID=% id=%", texture_guid, id);
	return result;
}

get_tilemap :: (id : s64) -> *TileMap{
	result := table_find_pointer(*tilemaps, id);
	assert(result != null, "Tilemap ID not found: %", id);
	return result;
}

is_valid_tilemap_id :: (id : s64) -> bool {
	return table_contains(*tilemaps, id);
}

is_valid :: (tg : *TileGrid) -> bool{
	return tg.layers.count > 0;
}

tilegrid_reset :: (tg : *TileGrid) {
	for * tg.layers {
		string_reset(*it.name);
	}
	array_reset(*tg.layers);
	tg.position = .{};
}

tilegrid_add_layer :: (tg : *TileGrid, name : string) {
	layer := array_add(*tg.layers);
	layer.name = sprint(name);
}

tilegrid_remove_layer :: (tg : *TileGrid, layer : s64) {
	assert(layer >= 0 && layer < tg.layers.count, "layer=%", layer);
	string_reset(*tg.layers[layer].name);
	array_unordered_remove_by_index(*tg.layers, layer);
}

tilegrid_clear_layer :: (tg : *TileGrid, layer : s64) {
	assert(layer >= 0 && layer < tg.layers.count, "layer=%", layer);
	for tg.layers[layer].grid {
		erase_tilegrid_cell(tg, layer, it_index.x, it_index.y);
	}
}

get_tilegrid_coords_from_pos :: (tg : *TileGrid, pos : Vector2) -> (x : s64, y : s64) {
	assert(is_pos_in_tilegrid(tg, pos));
	p := pos - tg.position;
	x := cast(s64)(p.x / tg.CELL_SIZE);
	y := cast(s64)(p.y / tg.CELL_SIZE);
	return x, y;
}

get_pos_in_tilegrid :: (tg : *TileGrid, x : s64, y : s64) -> Vector2 {
	result := Vector2.{
		(x+0.5) * tg.CELL_SIZE + tg.position.x,
		(y+0.5) * tg.CELL_SIZE + tg.position.y
	};
	assert(is_pos_in_tilegrid(tg, result), "result:% | %,%", result, x, y);
	return result;
}

is_pos_in_tilegrid :: (tg : *TileGrid, pos : Vector2) -> bool {
	assert(is_valid(tg));
	return pos.x >= tg.position.x 
		&& pos.y >= tg.position.y 
		&& pos.x <= tg.position.x+(tg.CELL_SIZE*tg.layers[0].grid.count_x)
		&& pos.y <= tg.position.y+(tg.CELL_SIZE*tg.layers[0].grid.count_y);
}

set_tilegrid_cell :: (tg : *TileGrid, layer : s64, x : s64, y : s64, tm_id : s64) {
	assert(is_valid(tg));
	assert(tm_id >= 0);
	assert(layer >= 0 && layer < tg.layers.count);

	if tm_id != 0 {
		assert(is_valid_tilemap_id(tm_id));

		entry := TileGridEntry.{tm_id, 0};
		grid_set(*tg.layers[layer].grid, x, y, entry);
		assert(grid_occupied(*tg.layers[layer].grid, x, y));
	}
	else {
		grid_remove(*tg.layers[layer].grid, x, y);
	}
	
	// update slice of all surrounding grid cells
	set_tilegrid_slice(tg, layer, x, y);
	set_tilegrid_slice(tg, layer, x+1, y);
	set_tilegrid_slice(tg, layer, x, y+1);
	set_tilegrid_slice(tg, layer, x-1, y);
	set_tilegrid_slice(tg, layer, x, y-1);
}

set_tilegrid_slice :: (tg : *TileGrid, layer : s64, x : s64, y : s64) {
	if !grid_occupied(*tg.layers[layer].grid, x, y) return;

	entry := grid_get(*tg.layers[layer].grid, x, y);
	entry.slice = get_tilegrid_slice(tg, layer, x, y);
	grid_set(*tg.layers[layer].grid, x, y, entry);
}

//@OPTIMIZE not sure if return-by-value is good idea here
get_tilegrid_entry :: (tg : *TileGrid, layer : s64, x : s64, y : s64) -> TileGridEntry {
	return grid_get(*tg.layers[layer].grid, x, y);
}

erase_tilegrid_cell :: (tg : *TileGrid, layer : s64, row : s64, col : s64) {
	set_tilegrid_cell(tg, layer, row, col, 0);
}

get_tilegrid_slice :: (tg : *TileGrid, layer : s64, x : s64, y : s64) -> u8 {
	grid := *tg.layers[layer].grid;
	if(has_neighbor(grid, x, y, .North|.East|.South|.West)) return 9;

	if(has_neighbor(grid, x, y, .North|.West|.South)) return 10;
	if(has_neighbor(grid, x, y, .North|.East|.South)) return 8;
	if(has_neighbor(grid, x, y, .East|.South|.West)) return 13;
	if(has_neighbor(grid, x, y, .North|.East|.West)) return 5;

	if(has_neighbor(grid, x, y, .West|.South)) return 14;
	if(has_neighbor(grid, x, y, .East|.South)) return 12;
	if(has_neighbor(grid, x, y, .North|.South)) return 11;
	if(has_neighbor(grid, x, y, .North|.West)) return 6;
	if(has_neighbor(grid, x, y, .North|.East)) return 4;
	if(has_neighbor(grid, x, y, .East|.West)) return 1;

	if (has_neighbor(grid, x, y, .North)) return 7;
	if (has_neighbor(grid, x, y, .East)) return 0;
	if (has_neighbor(grid, x, y, .South)) return 15;
	if (has_neighbor(grid, x, y, .West)) return 2;
	return 3;
}

tilegrid_shift_layer_up :: (tg : *TileGrid, layer : s64) -> (changed:bool, new_layer_index:s64){
	if layer == tg.layers.count-1 return false, layer;

	assert(layer >= 0 && layer < tg.layers.count-1, "%", layer);
	temp := tg.layers[layer];
	tg.layers[layer] = tg.layers[layer+1];
	tg.layers[layer+1] = temp;
	return true, layer+1;
}

tilegrid_shift_layer_down :: (tg : *TileGrid, layer : s64) -> (changed:bool, new_layer_index:s64){
	if layer == 0 return false, layer;

	assert(layer > 0 && layer <= tg.layers.count-1, "%", layer);
	temp := tg.layers[layer];
	tg.layers[layer] = tg.layers[layer-1];
	tg.layers[layer-1] = temp;
	return true, layer-1;
}

draw_tilemap :: (tilemap_id : s64, slice : u8, window_pos : Vector2, scale := Vector2.{1,1}, shader := ShaderTexture.PalletTint, tint := WHITE, use_window_scale := true) {
	tm := get_tilemap(tilemap_id);
	assert(is_valid(tm.texture_guid));
	tasset := asset_get(tm.texture_guid, TextureAsset);
	
	// uv calculation based on slice
	assert(slice >= 0 && slice <= 15, "slice=%", slice);
	slice_x := slice % 4;
	slice_y := slice / 4;
	CELL_SIZE :: 32.;
	subX : float = slice_x*CELL_SIZE;
    subY : float = slice_y*CELL_SIZE;
    subW : float = CELL_SIZE;
    subH : float = CELL_SIZE;

	texW := tasset.texture.width;
	texH := tasset.texture.height;
	uv0x := Vector2.{subX / texW, subY / texH};
    uv1x := Vector2.{(subX+subW) / texW, subY / texH };
    uv2x := Vector2.{(subX+subW) / texW, (subY+subH) / texH};
    uv3x := Vector2.{subX / texW, (subY+subH) / texH};

    ws := ifx use_window_scale then window.aspect else 1.;
	h := Vector2.{CELL_SIZE*scale.x*ws*0.5, 0};
    v := Vector2.{0, CELL_SIZE*scale.y*ws*0.5};
	p0 := window_pos - h - v;
    p1 := window_pos + h - v;
    p2 := window_pos + h + v;
    p3 := window_pos - h + v;
	set_shader(*tasset.texture, shader);
    immediate_quad(p0, p1, p2, p3, tint, uv0=uv0x, uv1=uv1x, uv2=uv2x, uv3=uv3x);
}


// ~~~~~ Termianl ~~~~~

terminal_prompt : string;
terminal_id : s64;
terminal_auto_complete := Auto_Complete.{terminal_cmds_auto_complete, null};

TerminalCommand :: struct {
	text : string;
	proc : TerminalCmdProc;
}

terminal_cmds : [..] TerminalCommand;

TerminalCmdProc :: #type (cmd : TerminalCommand, args: .. Any);

terminal_cmds_auto_complete :: (input: string, data: *void) -> (results: [] string, longest_match_length: int) {
    results: [..] string;
    longest_match_length := 0;
    #if DEVELOPER {
    	for terminal_cmds {
	        count := begins_with_count(it.text, input);
	        if count == input.count {
	            array_add(*results, it.text);
	            longest_match_length = max(longest_match_length, input.count);
	        }
	        longest_match_length = max(longest_match_length, count);
	    }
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

// Register a single command
register_cmd :: (text : string, proc : TerminalCmdProc) {
	// skip duplicates, @TODO not sure if we should log anything?
	for terminal_cmds { if it.text == text return; }

	cmd := TerminalCommand.{ text, proc };
	array_add(*terminal_cmds, cmd);
}

// Register all default commands with the engine
register_commands :: () {
	#if !DEVELOPER return;

	// Register all plugins with a default command matching the plugin name
	for config.plugins {
		register_cmd(it.name, (cmd : TerminalCommand, args: .. Any) { 
			set_plugin(cmd.text); 
		} );
	}

	register_cmd("help", (cmd : TerminalCommand, args: .. Any) {
		print("Registered Commands\n");
		for terminal_cmds {
			log("\t%\n", it.text);
		}
	});

	register_cmd("toggle_ui", (cmd : TerminalCommand, args: .. Any) { 
		debug_ui_enabled = !debug_ui_enabled; 
	});
	register_cmd("toggle_mute", (cmd : TerminalCommand, args: .. Any) { 
		toggle_mute(); 
	});
	register_cmd("fps", (cmd : TerminalCommand, args: .. Any) {  
		config.fps_unlimitted = !config.fps_unlimitted; 
	});

	register_cmd("assets_reload", (cmd : TerminalCommand, args: .. Any) { 
		assets_reset();
		assets_init();
	});

	register_cmd("list_assets", (cmd : TerminalCommand, args: .. Any) { 
		log("Registered asset GUIDs | count=%\n", assets.table.count);
		for assets.table {
			log("\t%\n", it.guid);
		}
	});

	register_cmd("shader_init", (cmd : TerminalCommand, args: .. Any) { 
		shader_init();
	} );
}

// Render terminal UI and command processing
terminal_rendering :: () {
	if !terminal_enabled  return;

	k := window.height * .1;
	w := cast(float)window.width;
	r := get_rect(0, 0, w, hud_font.character_height*1.35);
	text_theme := hud_theme.text_input_theme;
	text_theme.alignment = .Left;
	text_theme.font = hud_font;
	action, input := text_input(r, terminal_prompt, *text_theme, identifier=terminal_id, input_action=.ACTIVATE, auto_complete=terminal_auto_complete);
	// process console cheats
	if action & .ENTERED  {
		terminal_id += 1;
		terminal_prompt = "";
		found, cmd, args := split_from_left(input, " ");
		//@TODO clean up the ugly duplicated code
		//@OPTIMIZE faster lookup with a hash map
		if found {
			for terminal_cmds { 
				if cmd == it.text {
					it.proc(it, args); 
					terminal_enabled = false;
					break;
				}
			}
		}
		else {
			for terminal_cmds { 
				if input == it.text {
					 it.proc(it);
					 terminal_enabled = false;
					 break;
				}
			}
		}
	}
}

// plugin .ini settings
load_configs :: (name : string) {
	path := tprint("%/%.ini", paths.config, name);
	buffer, success := read_entire_file(path);
	defer(free(buffer));

	if !success {
		log_error("Failed to load config: %\n", path);
		return;
	}

	lines := split(buffer, "\n");
	for lines {
		line := trim(it);

		if line.count == 0 continue;
		if begins_with_nocase(line, "#") continue;

		statement := split(line, "=");

		if statement.count != 2 {
			log_error("\t[ERROR] malformed line: %\n", line);
			continue;
		}

		key := statement[0];
		value := trim(statement[1]);
	}

	log("~~~ Loaded configs: % ~~~\n", path);
}

//@TODO section configs
get_config :: (plugin : string, key : string) -> string {
	return "UNDEFINED";
}

Entity :: struct {
	position : Vector3;
	scale := Vector3.{1,1,1};
	rotation : float; //degrees
	flags : EntityFlags;
	
	rid : string; //reference asset id
	script : string;// .lua script path, @TODO might put this into rid

	owner : *Entity;
	label : string; //unique id
	frame := 0;		//timeline data
	layer := 0;		//timeline data

	children : [..]*Entity;

	proc_begin 		: EntityProc;
	proc_end 		: EntityProc;
	proc_tick 		: EntityProc_Tick;
	proc_render 	:= entity_render;
}

EntityProc 			:: #type (e : *Entity);
EntityProc_Tick 	:: #type (e : *Entity, dt : float);
EntityProc_Render 	:: #type (e : *Entity, dt : float);

EntityFlags :: enum {
	Initialized :: 1;
}

entity_init :: (owner : *Entity) -> *Entity {
	e := pool_alloc(*assets.entity);
	assert(e != null);
	e.owner = owner;
	e.flags |= .Initialized;
	return e;
}

entity_remove :: (entity : *Entity) {
	assert(entity != null);
	//array_reset(entity.children); @TODO don't think we need to do this if we pool_remove
	string_reset(*entity.label);
	pool_remove(*assets.entity, entity);
}

entity_child_init :: (owner : *Entity) -> *Entity {
	child := entity_init(owner);
	child.owner = owner;
	array_add(*owner.children, child);
	return child;
}

is_valid :: (e : *Entity) -> bool {
	return e != null && has_flag(e, .Initialized);
}

has_flag :: (e : *Entity, flag : EntityFlags) -> bool {
	return e != null && (e.flags & flag) != 0;
}

asset_save :: (entity : *Entity, builder : *String_Builder) {
	//@TODO generalize our type

	print_to_builder(builder, "[Entity]\n");

	if is_valid(entity.rid) {
		print_to_builder(builder, "rid=%\n", entity.rid);
	}

	print_to_builder(builder, "label=%\n", entity.label);
	print_to_builder(builder, "pos=%,%,%\n", entity.position.x, entity.position.y, entity.position.z);
}

entity_render :: (e : *Entity, dt : float) {
	//@TODO need to decide how we want to renderer multiple guid types
	// clip / texture / script / sound

	assert(is_valid(e.rid));
	assert(asset_exists(e.rid));

	pos := Vector2.{e.position.x, e.position.y};
	pos.x += e.owner.position.x;
	pos.y += e.owner.position.y;
	wpos := local_to_window(e.owner, pos);
	wx := local_to_window(e.owner, e.owner.scale.x);
	wy := local_to_window(e.owner, e.owner.scale.y);

	asset := asset_get(e.rid);

	if asset.type == "Clip" {
		//@TODO need to decide how we want to ref and update shallow refs like this.
		clip := cast(*Clip)asset;
		clip.position = e.position;
		clip.scale = e.scale;
		clip.owner = e;
		clip_render(clip, dt);
	}

	if asset.type == "Texture" {
		draw_texture(e.rid, wpos, Vector2.{wx,wy});
	}
}

entity_run_script :: (entity : *Entity, vm : *lua_State) {
	if is_valid(entity.script) {
		lua_run_script(vm, entity.script);
	}
	
	for entity.children {
		entity_run_script(it, vm);
	}
}


// ~~~ Clips ~~~ 

Clip :: struct {
	#as using asset : Asset;
	type = "Clip";
	version = 1;

	// this clip is also an Entity, it can be nested in other clips
	#as using entity : Entity;

	// Clip Asset data
	clipflags := ClipFlags.None;
	stage_size := Vector2.{256,256}; //world units
	stage_color := GREY;
	stage_color_outline := BLACK;
	fps := 30;
	FPS_MAX :: 60;
	layers : [..] ClipLayer;
	frames : [..] ClipFrame;

	camera : Camera;
	
	// for editor selections, meh
	active_layer_idx := 0;
	active_frame_idx := 0;
}

ClipFlags :: enum_flags {
	None :: 0;
	RenderWithStageOnly :: 1; // enable rendering cutoff for stage
	RenderStageBG		:: 1<<1; // colored bg
	RenderStageOutline	:: 1<<2; // outline rendered on top
	RenderStageOrigin	:: 1<<3; // draw a little square in the origin

	Playing 	:: 1<<15;
}

is_valid :: (clip : *Clip) -> bool {
	return clip != null && has_flag(clip, EntityFlags.Initialized);
}

has_flag :: (clip : *Clip, flag : ClipFlags) -> bool {
	return clip.clipflags & flag != 0;
}

clip_toggle :: (clip : *Clip, flag : ClipFlags) {
	if has_flag(editor.clip, flag) 	editor.clip.clipflags &= ~flag;
	else			 				editor.clip.clipflags |= flag;
}

local_to_window :: (entity : *Entity, value : float) -> float {
	//@TODO camera.zoom calculations
	//@TODO entity zoom
	return scalar_to_window(value);
}

local_to_window :: (entity : *Entity, local_pos : Vector2) -> Vector2 {
	lv := local_pos;
	//cv.x -= clip.camera.x; //@TODO dunno what we're doing with camera
	//cv.y -= clip.camera.y;
	result := vec_to_window(lv);
	return result;
}

local_to_window :: (entity : *Entity, local_pos : Vector3) -> Vector2 {
	return local_to_window(entity, vec2(local_pos));
}

clip_init :: (guid : string) -> bool, *Clip {
	id := guid;
	attempt := 0;
	MAX_ATTEMPTS :: 100;
	while asset_exists(id) && attempt < MAX_ATTEMPTS {
		id = tprint("%_%", guid, attempt);
		attempt += 1;
	}

	if asset_exists(id) {
		log_error("failed to create new asset %", id);
		return false, null;
	}

	clip := pool_alloc(*assets.clips);
	clip_layer_add(clip);
	clip_frame_add(clip);

	asset_register(id, clip);
	return true, clip;
}

clip_reset :: (clip : *Clip) {
	//@TODO cleanup all layer/frame data
}

asset_save :: (clip : *Clip) {
	builder := asset_save_pre(clip);

	// layer + frame data
	print_to_builder(*builder, "script=%\n", clip.script);
	print_to_builder(*builder, "layers=%\n", clip.layers.count);
	print_to_builder(*builder, "frames=%\n", clip.frames.count);

	for clip.children {
		asset_save(it, *builder);
	}

	asset_write(clip, *builder);
}

asset_load_clip :: (using asset : *Asset, lines : []string) -> *Clip {
	assert(lines.count > 0);

	clip := pool_alloc(*assets.clips);
	asset_register(guid, clip); //@TODO generalize to 

	if version != clip.version {
		log("version mismatch, v% but found v%\n", clip.version, version);
		return clip;
	}

	//@TODO this parser is pretty scuffed.
	// need to program this properly as a recursive tree parse.

	for lines {
		if it.count == 0 continue;

		valid, key, value := asset_parse_line(it);

		if key == "script" { clip.script = sprint(value); }

		if key == "layers" {
			n := string_to_int(value);
			assert(n>0, "%", asset.guid);
			for 0..n-1 {
				clip_layer_add(clip);
			}
		}

		if key == "frames" {
			n := string_to_int(value);
			assert(n>0, "%", asset.guid);
			for 0..n-1 {
				clip_frame_add(clip);
			}
		}

		if key == "[Entity]"{
			//@TODO move to asset_load(entity);

			e := entity_child_init(clip);

			asset_parse_entity :: (e : *Entity, lines : []string, line_num : s64) {
				ln := lines[line_num];
				valid, key, value := asset_parse_line(ln);
				
				if key=="rid" 	e.rid = sprint(value);
				if key=="label"  e.label = sprint(value);
				if key=="script"  e.script = sprint(value);

				if key=="pos" {
					vec := split(value, ",");
					assert(vec.count == 3);
					e.position.x = string_to_float(vec[0]);
					e.position.y = string_to_float(vec[1]);
					e.position.z = string_to_float(vec[2]);
				}
			}
			//@TODO scuffed parsing
			asset_parse_entity(e, lines, it_index+1);
			asset_parse_entity(e, lines, it_index+2);
			asset_parse_entity(e, lines, it_index+3);
		}
	}

	// script validation, 
	//@TODO check if file exists
	//!file_exists(clip.script) || 
	if !is_valid(clip.script) {
		clip.script = sprint("default.lua");
	}

	return clip;
}

// reset runtime data
asset_reset :: (asset : *Clip) {
	assert(asset != null);
	
	success, _ := table_remove(*assets.table, asset.guid);
	assert(success);

	// need to remove from pool first before resetting asset.guid
	// otherwise we won't find this value in the pool 
	pool_remove(*assets.clips, asset);

	string_reset(*asset.guid);
	string_reset(*asset.script);
	array_reset(*asset.layers);
	array_reset(*asset.frames);
}

//@TODO might need these?
//clip_begin :: (clip : *Clip) {
//	log("Clip begin: %\n", clip.guid);
//}

//clip_end :: (clip : *Clip) {
//	//lua_shutdown(clip.vm);
//	//clip.vm = null;
//}

//clip_tick :: (clip : *Clip, dt : float) {
//	//lua_clip_update(dt);
//}


//@TODO probably can generalize this down to the entity
clip_render :: (clip : *Clip, dt : float) {
	vpos := vec_to_window(.{0,0});
	viewport := Box.{vpos.x, vpos.y, 
		local_to_window(clip, clip.stage_size.x), 
		local_to_window(clip, clip.stage_size.y)};

	if has_flag(clip, .RenderStageBG) draw_square(viewport, clip.stage_color);

	if has_flag(clip, .RenderWithStageOnly) {
		x0 := cast(s32)(viewport.x - viewport.w/2.);
		y0 := cast(s32)(viewport.y - viewport.h/2.);
		x1 := cast(s32)(viewport.x + viewport.w/2.);
		y1 := cast(s32)(viewport.y + viewport.h/2.);
		set_scissor(x0,y0,x1,y1);
	}
	
	//@TODO render order by layer

	for clip.children {
		entity_render(it, dt);
	}

	if has_flag(clip, .RenderWithStageOnly) clear_scissor();
	if has_flag(clip, .RenderStageOutline) draw_box(viewport, clip.stage_color_outline);
	if has_flag(clip, .RenderStageOrigin) draw_square(Box.{vpos.x, vpos.y ,4,4}, YELLOW);

	{ // little dot in the world origin
		clip_origin := local_to_window(clip, clip.position);
		draw_square(Box.{clip_origin.x, clip_origin.y ,4,4}, RED);
	}
}

ClipLayer :: struct {
	//name : string; //@TODO for editor
}

ClipFrame :: struct {
	start := 0;
	end := 0;
}

clip_layer_add :: (clip : *Clip) {
	array_add(*clip.layers);
	clip_layer_select(clip, clip.layers.count-1);	

	//just leaving this breadcumb here. We might want to stuff this with data.
	//layer := array_add(*clip.layers);
}

clip_layer_delete :: (clip : *Clip, index : s64) {
	if clip.layers.count <= 0 return;
	if index < 0 || index >= clip.layers.count return;
	array_ordered_remove_by_index(*clip.layers, index);
}

//@TODO don't know if we need this
clip_layer_get_active :: (clip : *Clip) -> *ClipLayer {
	if clip.layers.count == 0 return null;
	return *clip.layers[clip.active_layer_idx];
}

clip_layer_select :: (clip : *Clip, index : s64) -> *ClipLayer {
	clip.active_layer_idx = index;
	return clip_layer_get_active(clip);
}

clip_frame_add :: (clip : *Clip) -> *ClipFrame{
	frame := array_add(*clip.frames);
	return frame;
}

clip_frame_select :: (clip : *Clip, frame : s64) {
	assert(frame >= 0 && frame < clip.frames.count);
	clip.active_frame_idx = frame;
}

clip_frame_step :: (clip : *Clip) {
	//@TODO
}


#import "Basic";
#import "System";
#import "File";
#import "File_Utilities";
#import "String";
#import "Window_Creation";
#import "Input";
#import "Math";
#import "Random";
#import "Simp";
#import "GL";
#import "GetRect";
using Sound :: #import "Sound_Player";
#import "Hash_Table";
#import "Hash";

#load "lua.jai";
