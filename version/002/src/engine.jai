// engine.jai - Portable chunk between projects
// v0.3 / 1 Sept 2025

window : Window_Type;
window_width := 0;
window_height := 0;
window_aspect := 1.0;
window_quit := false;

mute := false;
music_stream : *Sound_Stream;

exe_path : string;
root_path : string;
asset_path : string;
img_path : string;

debug_camera_rendering := false;
debug_camera_control := false;
debug_mouse_position := false;
debug_colliders := false;

ENABLE_FRUSTRUM_CULLING :: true;

EngineConfig :: struct {
	name : string = "Default";
	width := 640;
	height := 480;
	aspect : float; 
	x := 0;
	y := 0;
	bg_color := WHITE;

	begin_func : EngineBeginFunc;
	tick_func : EngineTickFunc;
	render_pre_func : EngineRenderFunc;
	render_post_func : EngineRenderFunc;

	asset_folder : string;
	img_folder := "img";
	font : string;

	fps := 144;
	vsync := true;

	debug_ui_enabled := false;
}
config : EngineConfig;

EngineBeginFunc :: #type ();
EngineTickFunc :: #type (dt : float);
EngineRenderFunc :: #type ();


Entity :: struct {
	id := -1;
	position : Vector2;
	prev_position : Vector2;
	direction : Vector2;
	velocity : Vector2;
	linear_drag := 800; 	// linear reduction in velocity on each tick
	bounce := 0.5; 			// amount we bounce off a collision
	scale := Vector2.{1,1};

	body : Collider;
	partition_cell_x := 0;
	partition_cell_y := 0;

	sprite : Sprite;

	begin : EntityBeginFunc;
	tick : EntityTickFunc;
	render : EntityRenderFunc;
}

MAX_ENTITY_COUNT :: 4096;
entities : [MAX_ENTITY_COUNT] Entity;

EntityBeginFunc :: #type (entity : *Entity);
EntityTickFunc :: #type (entity : *Entity, dt : float);
EntityRenderFunc :: #type (entity : *Entity);

dt: float = 0.;
last_time:  float64;
DT_MAX : float : 0.15;
fps : float = 0.;

// ui
hud_font : *Dynamic_Font;
hud_font_height := 36;
engine_hud_enabled := true;

Camera :: struct {
	position : Vector2;
	zoom := 1.0;
}
camera : Camera;

// Colors
WHITE 		:: Vector4.{1,1,1,1};
RED 		:: Vector4.{1,0,0,1};
GREEN 		:: Vector4.{0,1,0,1};
BLUE 		:: Vector4.{0,0,1,1};
MAGENTA 	:: Vector4.{1,0,1,1};
YELLOW 		:: Vector4.{1,1,0,1};
CYAN 		:: Vector4.{0,1,1,1};


engine_init :: (cfg : EngineConfig) {
	print("Initializing ENGINE core\n");

	assert(cfg.tick_func != null);
	config = cfg;

	exe_path = get_path_of_running_executable();
	root_path = path_strip_filename(exe_path);
	asset_path = join(root_path, cfg.asset_folder);
	img_path = join(asset_path, cfg.img_folder);
	engine_hud_enabled = config.debug_ui_enabled;

	window_width = config.width;
	window_height = config.height;
	resize_viewport();
	camera_reset();

	window = create_window(window_name=cfg.name, 
		width=window_width, height=window_height,
		window_x = cfg.x, window_y = cfg.y);

	set_render_target(window);

	init_textures();
	init_sound();
	init_particles();
	init_ui();

	//@TODO put behind a runtime config, not sure what that default value needs to be
	if !config.vsync {
		wglSwapIntervalEXT(0);
	}

	for entities if it.begin { it.begin(*it); }
	config.begin_func();

	while !window_quit {
		reset_temporary_storage();
	
		update_window_events();
		for event : events_this_frame {
			if event.type == .QUIT || is_input_pressed(.ESCAPE) {
	            window_quit = true;
	            return;
	        }
	    }
	    if is_input_pressed(.F1)  	engine_hud_enabled = !engine_hud_enabled;
	    if is_input_pressed(.F2)  	toggle_mute();
	    if is_input_pressed(.F3) 	camera_reset();
	    if is_input_pressed(.F4) 	debug_camera_rendering = !debug_camera_rendering;
	    if is_input_pressed(.F5) 	debug_mouse_position = !debug_mouse_position;
	    if is_input_pressed(.F6) 	debug_colliders = !debug_colliders;
	    if is_input_pressed(.F7) 	camera.zoom += 0.1;
	    if is_input_pressed(.F8) 	camera.zoom -= 0.1;
	    if is_input_pressed(.F9) 	debug_camera_control = !debug_camera_control;

		// window resizing
		for get_window_resizes() {
            update_window(it.window);
            if it.window == window {
                should_reinit := (it.width != window_width) || (it.height != window_height);

                window_width  = it.width;
                window_height = it.height;

                if should_reinit {
                	init_ui();
                	resize_viewport();
                }
            }
        }
    	update_mouse();
    	Sound.update();

    	// time updates
		now := seconds_since_init();
    	delta : float64 = now - last_time;
    	dt = cast(float) delta;
    	last_time = now;
    	fps = 1 / dt;

    	if dt > DT_MAX dt = DT_MAX;

		config.tick_func(dt);
		for * entities if it.id != -1 { sprite_tick(it, dt); }
		for live_emitters { tick_emitter(it, dt); }

		physics_step(dt);

	    if debug_camera_control {
	    	DEBUG_CAM_SPEED :: 1000.;
	    	if is_input_down(.ARROW_RIGHT) camera.position.x += DEBUG_CAM_SPEED * dt;
	    	if is_input_down(.ARROW_LEFT) camera.position.x -= DEBUG_CAM_SPEED * dt;
	    	if is_input_down(.ARROW_UP) camera.position.y += DEBUG_CAM_SPEED * dt;
	    	if is_input_down(.ARROW_DOWN) camera.position.y -= DEBUG_CAM_SPEED * dt;
	    }

		// ~~~ rendering ~~~ 
		{
			c := config.bg_color;
			clear_render_target(c.x, c.y, c.z, c.w);

			config.render_pre_func();

			// sprite rendering, sorted by position.y
			//@TODO spatial partition
			sorted_entities : [..] *Entity;
			for e : entities {
				if e.id == -1 continue;

				if ENABLE_FRUSTRUM_CULLING
				{
					//skip entities not in view
					//@TODO prob not precise with all of sprite's variables
					ep := coords_world_to_window(e.position);
					ew := e.sprite.size.x;
					eh := e.sprite.size.y;
					if ep.x < -ew || ep.x > (window_width+ew) || ep.y < -eh || ep.y > (window_height+eh) 
						continue;
				}
				
				idx := 0;
				for sorted_entities {
					if e.sprite.layer > it.sprite.layer {
						idx += 1;
						continue;
					}
					if e.sprite.layer < it.sprite.layer {
						break;
					}
					//@TODO needs to factor in entity relative offset if attached to parent
					if e.position.y < it.position.y {
						idx += 1;
						continue;
					}
				}
				array_insert_at(*sorted_entities, *e, idx);
			}

			for sorted_entities {
				assert(it.id != -1);
				render_sprite(*it.sprite, it.position, it.scale);
			}
			array_reset(*sorted_entities);

			for live_emitters render_emitter(it);

			config.render_post_func();

			if debug_camera_rendering
			{
				radius := 5.;
				world_origin := Vector2.{0,0};
				world_origin_window := coords_world_to_window(world_origin);
				draw_circle(world_origin_window, radius, color=BLUE);

				cam_pos_window := coords_world_to_window(camera.position);
				cam_pos_window.x -= window_width/2.;
				cam_pos_window.y -= window_height/2.;
				draw_circle(cam_pos_window, radius, color=RED);

				cam_pos_window_center := coords_world_to_window(camera.position);
				draw_circle(cam_pos_window_center, radius, color=GREEN);
			}
			if debug_mouse_position {
				radius := 5.;
				draw_circle(mouse_pos_window, radius*1.5, color=MAGENTA);

				mp := coords_world_to_window(mouse_pos_world);
				draw_circle(mp, radius, color=YELLOW);
			}

			if debug_colliders {
				draw_debug_colliders();
			}

			if engine_hud_enabled {
				draw_text :: (line : s64, format_string: string, args: .. Any) {
					text := tprint(format_string, ..args);
					text_width := prepare_text(hud_font, text);
					text_x := window_width - text_width;
				    text_y := window_height - hud_font.character_height * line;
				    draw_prepared_text(hud_font, text_x, text_y, GREEN);
				}
				draw_text(1, "Quit [ESC]");
				draw_text(2, "Engine HUD (%) [F1]", engine_hud_enabled);
				draw_text(3, "Mute (%) [F2]", mute);
				draw_text(4, "Reset Cam [F3]");
				draw_text(5, "Draw Debug Cam (%) [F4]", debug_camera_rendering);
				draw_text(6, "Draw Debug Mouse (%) [F5]", debug_mouse_position);
				draw_text(8, "fps=%", formatFloat(fps, trailing_width=2));
			}

			swap_buffers(window);
		}
		

		//@TODO proper fps
		//https://github.com/QuattroMusic/6502-Simulator/blob/main/src/engine/core.jai#L49-L65
		if config.fps != -1 {
			delay : s32 = cast(s32)((1.0 / config.fps) * 1000);
			sleep_milliseconds(delay);
		}
	}

	print("Teardown ENGINE core\n");
	sound_player_shutdown();
}

is_input_pressed :: (key : Key_Code) -> bool {
	return input_button_states[key] & .START != 0;
}

is_input_down :: (key : Key_Code) -> bool {
	return input_button_states[key] & .DOWN != 0;
}

is_input_released :: (key : Key_Code) -> bool {
	return input_button_states[key] & .END != 0;
}

resize_viewport :: () {
	if !window_height return;

	window_aspect = window_width / cast(float)window_height;
}

camera_reset :: (position :=  Vector2.{0,0}) {
	camera.position = position;
	camera.zoom = 1.;
}


//@CLEAN
//init_entity :: (tid : TextureID, size := Vector2.{32,32}, frames := 1,
//	play_length : float = 0) -> *Entity 
init_entity :: () -> *Entity {
	for * entities {
		if it.id != -1 
			continue;

		it.id = it_index;

		//@CLEAN
		//it.sprite = init_sprite(tid, frame_size=size, frame_count=frames, 
		//	texture_size=Vector2.{size.x*frames, size.y}, play_length=play_length);
		
		return it;
	}
	print("Failed to init new entity\n");
	return *entities[0];
}

deinit_entities :: () {
	for * entities {
		deinit_entity(it);
	}
}

//@TODO cleanup any allocations (sprites, sfx, etc)
deinit_entity :: (e : *Entity) {
	e.id = -1;
	e.body.type = .Inactive;
	e.sprite.visible = false;
}

draw_square :: (pos_window : Vector2, size : Vector2, color : Vector4) {
	set_shader_for_color(true);
    h := Vector2.{size.x * .5, 0};
    v := Vector2.{0, size.y * .5};
	p0 := pos_window - h - v;
    p1 := pos_window + h - v;
    p2 := pos_window + h + v;
    p3 := pos_window - h + v;
    immediate_quad(p0, p1, p2, p3, color);
}

draw_box :: () {
	//@TODO
}

// mostly copied from GetRect/color_picker.jai, draw_hsv_circle()
draw_circle :: (center_window : Vector2, radius_outer : float, radius_inner : float = 0, color : Vector4) {
	set_shader_for_color(true);
	
	NUM_SEGMENTS :: 100;
	last_p0, last_p1: Vector2 = ---;

	for i: 0..NUM_SEGMENTS - 1 {
        t := i / cast(float)(NUM_SEGMENTS - 1);

        radians := TAU * t;
        degrees: = 360.0 * t;
        dir := Vector2.{cos(radians), sin(radians)};

        p0 := center_window + dir * radius_outer;
        p1 := center_window + dir * radius_inner;

        if (i != 0) {
        	immediate_triangle(to_vec3(last_p0), to_vec3(last_p1), to_vec3(p1), color, color, color);
            immediate_triangle(to_vec3(last_p0), to_vec3(p1), to_vec3(p0), color, color, color);
        }

        last_p0 = p0;
        last_p1 = p1;
    }
}

draw_collider :: (pos : Vector2, collider : *Collider) {
	if collider.type == .Inactive return;

	p := coords_world_to_window(pos);
	r := collider.size.x;
	c := BLUE;
	if collider.type == {
		case .Dynamic; c = MAGENTA;
		case .Trigger; c = YELLOW;
	}
	if !collider.enabled c = RED;
	draw_circle(p, radius_outer=r, radius_inner=r-2, color=c);
}

draw_debug_colliders :: () {
	assert(debug_colliders);

	for entities {
		if it.id == -1 continue;

		draw_collider(it.position, *it.body);
	}
}

draw_physics_quads :: () {
	// only draw ones in the viewport
}

// ~~~~~~~ Collision / Util ~~~~~~~ 

BoxFloat :: struct {
	x : float = 0;
	y : float = 0;
	w : float = 0;
	h : float = 0;
}

BoxInt :: struct {
	x : s32;
	y : s32;
	w : s32;
	h : s32;
}

Collider :: struct {
	type := ColliderType.Inactive;
	shape := ColliderShape.Circle;
	size : Vector2;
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
	//Square @TODO
}

ColliderMask :: enum_flags u32 {
	Pawn;
	Wall;
	Item;
}


// ~~~ physics simulation ~~~
PHYSICS_ITERATIONS :: 1;
PHYSICS_SLEEP_THRESHOLD :: 0.0001;
PARTITION_CELL_SIZE :: 25.; // world units
PARTITION_RANGE :: 1;

pause_physics := false;

physics_step :: (dt : float) {
	if pause_physics return;

	// update previous pos
	for * entities {
		if it.id == -1 continue;

		if distance_squared(it.position, it.prev_position) < PHYSICS_SLEEP_THRESHOLD {
			it.body.asleep = true;
		}
		else {
			it.body.asleep = false;
			it.direction = normalize(it.position - it.prev_position);
		}

		it.prev_position = it.position;

		it.partition_cell_x = xx (it.position.x / PARTITION_CELL_SIZE);
		it.partition_cell_y = xx (it.position.y / PARTITION_CELL_SIZE);
	}

	// velocity 
	for *e : entities {
		if e.id == -1 continue;
		if !e.body.enabled continue;
		if e.body.type == .Static continue;

		e.position.x += e.velocity.x * dt;
		e.position.y += e.velocity.y * dt;
		drag := e.linear_drag * dt;
		if e.velocity.x > 0 {
			e.velocity.x = max(0., e.velocity.x - drag);
		}
		else if e.velocity.x < 0 {
			e.velocity.x = min(0., e.velocity.x + drag);
		}

		if e.velocity.y > 0 {
			e.velocity.y = max(0., e.velocity.y - drag);
		}
		else if e.velocity.y < 0 {
			e.velocity.y = min(0., e.velocity.y + drag);
		}
	}

	// collision resolution
	for 0..PHYSICS_ITERATIONS 
	{
		for *a : entities {
			if a.id == -1 continue;
			if !a.body.enabled continue;
			if a.body.asleep continue;
			if a.body.type != .Dynamic continue; 

			for *b : entities { //@TODO speed up with bin space partition?
				if a.id == b.id continue;
				if b.id == -1 continue;

				if !is_in_partition_range(a,b) continue;

				// a is overlapping b, resolve collision, move a out of b
				if is_overlap(a.position, *a.body, b.position, *b.body) {
					//@TODO we're doing this math twice
					apos := a.position;
					ar := a.body.size.x;
					bpos := b.position;
					br := b.body.size.x;
					dv := normalize(apos-bpos);
					dv *= ar + br - distance(apos, bpos); //overlap depth

					//@TODO distribute this move based on size/mass
					if b.body.type == {
						case .Dynamic; {
							a.position += dv/2;
							b.position -= dv/2;
						}
						case .Static; #through;
						case .Kinematic; {
							a.position += dv;
						}
					}
				}
			}
		}
	}
}

is_in_partition_range :: (e0 : *Entity, e1 : *Entity) -> bool {
	return abs(e0.partition_cell_x - e1.partition_cell_x) <= PARTITION_RANGE 
		&& abs(e0.partition_cell_y - e1.partition_cell_y) <= PARTITION_RANGE ;
}

is_in_circle :: (pos : Vector2, circle_center : Vector2, radius : float) -> bool {
	dist := distance(pos, circle_center);
	return dist < radius;
}

is_circle_overlap :: (c0 : Vector2, r0 : float, c1 : Vector2, r1 : float) -> bool {
	dist2 := distance_squared(c0, c1);
	return dist2 < (r0*r0 + r1*r1);
}

//@TODO account for multiple shapes
is_overlap :: (apos : Vector2, a : *Collider, bpos : Vector2, b : *Collider) -> bool{
	if !b.enabled return false;
	if b.type == .Inactive return false;
	if a.is_a & b.collides_with == 0 return false;

	return is_circle_overlap(apos, a.size.x, bpos, b.size.x);
}

linear_move :: (position : *Vector2, velocity : *Vector2, dt : float) {
    position.x += velocity.x * dt;
    position.y += velocity.y * dt;
}

get_window_aspect_scale :: () -> float {
	if window_aspect > config.aspect {
		return window_height / cast(float)config.height;
	}
	else {
		return window_width / cast(float)config.width;
	}
}

coords_world_to_window :: (v : Vector2) -> Vector2 {
	result := v - camera.position;

	scale := get_window_aspect_scale();
	scale *= camera.zoom;
	result.x *= scale;
	result.y *= scale;

	result.x += window_width/2.;
	result.y += window_height/2.;
	return result;
}

coords_window_to_world :: (v : Vector2) -> Vector2 {
	result := v;

	result.x -= window_width/2.;
	result.y -= window_height/2.;

	scale := get_window_aspect_scale();
	scale /= camera.zoom;
	result.x /= scale;
	result.y /= scale;

	result = result + camera.position;
	return result;
}

mouse_pos_window : Vector2;
mouse_pos_world : Vector2;

update_mouse :: (){
	x, y, success := get_mouse_pointer_position();
	if success {
		mouse_pos_window.x = cast(float)x;
		mouse_pos_window.y = cast(float)(window_height - y); // invery mouse y to start at bottom

		mouse_pos_world = coords_window_to_world(mouse_pos_window); 
	}
}


TextureAsset :: struct {
	id : s64;
	name : string;
	texture : Texture;
	loaded := false;
}

load_texture :: (name : string, out : *Texture) -> bool{
	path := tprint("%/%", img_path, name);
	return texture_load_from_file(out, path);
}


// ~~~~~~~ sprites ~~~~~~~ 

Sprite :: struct {
	initialized := false; //@TODO convert these bools to enum_flags
	layer := 0;
	size : Vector2;
	offset : Vector2;
	tint := WHITE;
	tint_mult := WHITE;
	texture : *Texture;
	texture_size : Vector2;
	frames : [..] SpriteFrame;
	frame_current := 0;
	play_length : float = 0;
	play_position : float = 0;
	play_rate : float = 1.0;
	playing := true;
	loop := true;
	visible := true;
	flipped := false;
}

SpriteFrame :: struct {
	index := 0;
	coords : BoxFloat;
	play_length : float = 0;
	play_start : float = 0;
}

init_sprite :: (tid : TextureID, frame_size := Vector2.{32,32}, 
	in_tint := Vector4.{1,1,1,1}, frames := 1, play_length : float = 0) -> Sprite 
{
	sprite := Sprite.{
		initialized = true,
		tint = in_tint,
		size = frame_size,

		//@TODO we're assuming a horizontal packing of frames, will be improved with atlas parsing
		texture_size = Vector2.{frame_size.x*frames, frame_size.y},
	};
	sprite.texture = *get_texture(tid).texture;
	assert(sprite.texture != null);

	for 0..frames-1 {
		frame := SpriteFrame.{
			index = it,
			coords = BoxFloat.{x=frame_size.x*it, y=0, w=frame_size.x, h=frame_size.y},
			play_length = play_length / frames,
			play_start = sprite.play_length,
		};
		sprite.play_length += frame.play_length;
		array_add(*sprite.frames, frame);
	}
	return sprite;
}

render_sprite :: (sprite : *Sprite, pos : Vector2, scale : Vector2) {
	if !sprite.initialized return;
	if !sprite.visible return;

	set_shader_for_images(sprite.texture);
    
    frame := sprite.frames[sprite.frame_current];

    texW := sprite.texture_size.x;
    texH := sprite.texture_size.y;

    subX : float = frame.coords.x;
    subY : float = frame.coords.y;
    subW : float = frame.coords.w;
    subH : float = frame.coords.h;

    uv0x := Vector2.{subX / texW, subY / texH};
    uv1x := Vector2.{(subX+subW) / texW, subY / texH };
    uv2x := Vector2.{(subX+subW) / texW, (subY+subH) / texH};
    uv3x := Vector2.{subX / texW, (subY+subH) / texH};

	h := Vector2.{frame.coords.w * .5 * scale.x, 0};
    v := Vector2.{0, frame.coords.h * .5 * scale.y};

    if sprite.flipped {
    	h *= -1;
    }

    p0 := coords_world_to_window(pos - h - v + sprite.offset);
    p1 := coords_world_to_window(pos + h - v + sprite.offset);
    p2 := coords_world_to_window(pos + h + v + sprite.offset);
    p3 := coords_world_to_window(pos - h + v + sprite.offset);

    color := sprite.tint * sprite.tint_mult;
    immediate_quad(p0, p1, p2, p3, color, uv0=uv0x, uv1=uv1x, uv2=uv2x, uv3=uv3x);
}

sprite_step :: (sprite : *Sprite) {
	if !sprite.initialized return;

	fc := sprite.frame_current;
	if fc+1 >= sprite.frames.count {
		if sprite.loop {
			sprite.frame_current = 0;
		}
		return;
	}
	sprite.frame_current = fc+1;
}

sprite_tick :: (e : *Entity, dt : float) {
	if !e.sprite.initialized return;
	if !e.sprite.playing return;

	e.sprite.play_position += (dt * e.sprite.play_rate);
	e.sprite.flipped = e.direction.x < 0;
	fc := e.sprite.frame_current;
	frame := e.sprite.frames[fc];
	if e.sprite.play_position > (frame.play_start + frame.play_length) {
		if e.sprite.loop {
			e.sprite.play_position = 0;
		}
		sprite_step(*e.sprite);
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


// ~~ Sound ~~

SfxAsset :: struct {
	id : s64;
	name : string;
	data : Sound_Data;
}

load_sound :: (name: string) -> Sound_Data {
    path := tprint("%/sound/%", asset_path, name);
    return load_audio_file(path);
}

play_sound :: (data: *Sound_Data, category := Sound_Category.GENERAL_SFX) -> *Sound_Stream {
    stream := Sound.make_stream(data, category);
    start_playing(stream);
    return stream;
}

play_music :: (data: *Sound_Data) {
	assert(music_stream == null);
	music_stream = Sound.make_stream(data, .MUSIC);
	set_repeating(music_stream, true);
    music_stream.user_volume_scale *= 0.15;
    start_playing(music_stream);
}

toggle_mute :: () {
	if mute {
		print("~~~ Sound UNMUTED ~~~\n");
		mute = false;
		set_master_volume(1);
	}
	else {
		print("~~~ Game MUTED ~~~\n");
		mute = true;
		set_master_volume(0);
	}
}


// ~~ Particle System ~~
// mostly copied from Invaders Jai example

Particle_Emitter :: struct {
    position : Vector2;
    velocity : Vector2;

    particles: [..] Particle;
    fadeout_period : float = 0.1;
    particles_per_second : float = 150;

    speed0 : float = 0;
    speed1 : float = 0.1;

    size0 : float = 0.001;
    size1 : float = 0.005;

    drag0 : float = 0.9999;
    drag1: float = 0.9;

    lifetime0: float = 0.4;
    lifetime1: float = 1.0;

    emitter_lifetime := -1.0;

    theta0: float = 0;
    theta1: float = TAU;

    color0: Vector4;
    color1: Vector4;

    elapsed : float = 0;
    remainder : float = 0;

    enabled := true;
    producing := true;
}

Particle :: struct {
    position: Vector2;
    velocity: Vector2;

    size     := 0.0;
    lifetime := 2.0;
    drag     := 1.0;

    elapsed  := 0.0;

    color:   Vector4;
}

particle_texture : Texture;
live_emitters : [..] *Particle_Emitter;

init_particles :: () {
	load_texture("particles/particle.png", *particle_texture);
}

deinit :: (emitter: *Particle_Emitter) {
    array_free(emitter.particles);
}

destroy :: (emitter: *Particle_Emitter) {
	array_ordered_remove_by_value(*live_emitters, emitter);  // Ordered remove, because we spawn some emitters in specific orders.
    deinit(emitter);
    free(emitter);
}

tick_emitter :: (emitter: *Particle_Emitter, dt: float) {
    sim_particle :: (p: *Particle, dt: float) {
        linear_move(*p.position, *p.velocity, dt);

        // @Incomplete: Apply correct drag over time.
        p.velocity *= p.drag;
        p.elapsed  += dt;
    }

    for * p: emitter.particles {
        sim_particle(p, dt);

        if p.elapsed > p.lifetime {
            remove p;
        }
    }

    dt_per_particle := 1.0 / emitter.particles_per_second;

    emitter.elapsed += dt;
    emitter.remainder += dt;

    if emitter.emitter_lifetime >= 0 then {
        emitter.emitter_lifetime -= dt;
        if emitter.emitter_lifetime < 0 then emitter.producing = false;
    }

    spawn_particle :: (emitter: *Particle_Emitter) -> *Particle {
        p := array_add(*emitter.particles);

        p.position = emitter.position;
        p.velocity = emitter.velocity;

        p.size = random_get_within_range(emitter.size0, emitter.size1);
        p.drag = random_get_within_range(emitter.drag0, emitter.drag1);
        p.lifetime = random_get_within_range(emitter.lifetime0, emitter.lifetime1);

        color_t := random_get_within_range(0, 1);
        p.color = lerp(emitter.color0, emitter.color1, color_t);

        speed := random_get_within_range(emitter.speed0, emitter.speed1);
        theta := random_get_within_range(emitter.theta0, emitter.theta1);

        ct := cos(theta);
        st := sin(theta);

        v_rel: Vector2 = ---;
        v_rel.x = speed * ct;
        v_rel.y = speed * st;

        p.velocity += v_rel;

        return p;
    }

    if emitter.producing then {
    	if emitter.enabled {
    		while emitter.remainder > dt_per_particle {
	            emitter.remainder -= dt_per_particle;
	            p := spawn_particle(emitter);
	            sim_particle(p, emitter.remainder);
	        }
    	}
    } else {
        if emitter.particles.count == 0 then {
            destroy(emitter);
        }
    }
}

render_emitter :: (emitter: *Particle_Emitter) {
	//@TODO generalize this to multiple textures per emitter
    set_shader_for_images(*particle_texture);

    for * emitter.particles {
        alpha := 1.0;

        // Fade particle if it's time to do so.
        tail_time := it.lifetime - it.elapsed;
        if tail_time < emitter.fadeout_period {
            t := tail_time / emitter.fadeout_period;
            if t < 0 then t = 0;
            if t > 1 then t = 1;

            alpha = t;
        }

        c := it.color;
        c.w *= alpha;

        pos := coords_world_to_window(it.position);
        s := it.size * window_width * .5;
        immediate_quad(pos.x-s, pos.y-s, pos.x+s, pos.y+s, c);
    }
}


// ~~~ UI ~~~
//@TODO move this up to where the other UI vars are
current_theme: s32 = xx Default_Themes.Default;
theme: Overall_Theme;

init_ui :: () {
	// ui, @TODO find a better way to soft code this font path
	pixel_height := window_height / hud_font_height;
	hud_font = get_font_at_size(asset_path, config.font, pixel_height);
    assert(hud_font != null);

    proc := default_theme_procs[current_theme];
    theme = proc();
    set_default_theme(theme);
}


#import "Basic";
#import "System";
#import "File";
#import "String";
#import "Window_Creation";
#import "Input";
#import "Math";
#import "Random";
#import "Simp";
#import "GL";
#import "GetRect";
using Sound :: #import "Sound_Player";

#load "assets.jai";
