// Game B prototype - 29 Aug 2025
//
// Idea: vampire-survior-like?

engine_cfg := EngineConfig.{
	name = "Game B",
	width = 640,
	height = 480,
	aspect = 640. / 480.,
	x = 500,
	y = 100,
	bg_color = COLOR_DARK,
	
	begin_func = game_begin,
	tick_func = game_tick,
	render_pre_func = game_render_pre,
	render_post_func = game_render_post,
	
	asset_folder = "assets",
	img_folder = "/img",

	//fps = -1, //144,
	vsync = false,

	debug_ui_enabled = false,
};

// ~~~~~~~ Colors ~~~~~~~ 
//SLSO8 Palette - https://lospec.com/palette-list/slso8
COLOR_DARK 		:: Vector4.{0.051, 0.169, 0.271, 1}; // dark blue
COLOR_DARK2		:: Vector4.{0.125, 0.235, 0.337, 1}; // blue
COLOR_DARK3		:: Vector4.{0.329, 0.306, 0.408, 1}; // dark purple
COLOR_DARK4		:: Vector4.{0.553, 0.412, 0.478, 1}; // purple
COLOR_LIGHT		:: Vector4.{1, 0.925, 0.839, 1}; 		// light yellow
COLOR_LIGHT2	:: Vector4.{1, 0.831, 0.639, 1};
COLOR_LIGHT3	:: Vector4.{1, 0.667, 0.369, 1};
COLOR_LIGHT4	:: Vector4.{0.816, 0.506, 0.349, 1};	// dark yellow

game_paused := false;
round_complete := false;

hero : *Actor;
input_up := false;
input_down := false;
input_right := false;
input_left := false;
input_space := false;

bugs_to_spawn := 50;
bug_count := 0;
bug_spawn_radius := 200.;

bgm_0 : Sound_Data;

main :: () {
	print("Game Init\n");
	engine_init(engine_cfg);
	game_teardown();
}

game_begin :: () {
	print("~~ Game Begin ~~\n");

	round_complete = false;
	play_sound(.RoundBegin);

	bgm_0 = load_sound("music/Three Red Hearts - Go.ogg");
	play_music(*bgm_0);

	// bg tiles
	origin := Vector2.{-160, -160};
	for i : 0..10 {
		for j : 0..10 {
			spawn(.Tile, Vector2.{origin.x + 32.*i, origin.y + 32.*j});
		}
	}

	hero = spawn(.Hero);
	assert(hero != null);

	bug_count = bugs_to_spawn;
	r := bug_spawn_radius;
	for 0..bugs_to_spawn-1 {
		pos : Vector2;
		pos.x = random_get_within_range(-r,r);
		pos.y = random_get_within_range(-r,r);
		spawn(.Bug, pos);
	}
}

game_teardown :: () {
	print("Game Teardown\n");

	actors_to_destroy := actors;
	for actors_to_destroy {
		destroy(it);
	}
	assert(actors.count == 0);

	//@TODO move this to engine.jai
	stop_stream_abruptly(*bgm_0);
	music_stream = null;
}

game_restart :: () {
	print("Game Restart\n");
	game_teardown();
	game_begin();
}

game_tick :: (dt : float) {

	if is_input_pressed(.TAB) toggle_pause();
	if is_input_pressed(.ENTER) game_restart();

	input_up = is_input_down(87) || is_input_down(.ARROW_UP); //w
	input_down = is_input_down(83) || is_input_down(.ARROW_DOWN); //s
	input_left = is_input_down(65) || is_input_down(.ARROW_LEFT); //a
	input_right = is_input_down(68) || is_input_down(.ARROW_RIGHT); //d
	input_space = is_input_pressed(.SPACEBAR);

    if game_paused  return;
    if round_complete return;

    for actors {
    	if it.actor_tick it.actor_tick(it, dt);
    }
}

toggle_pause :: () {
	game_paused = !game_paused;
	play_sound(.Pause);
}

game_render_pre :: () {
	for actors {
    	if it.actor_render_pre it.actor_render_pre(it, dt);
    }
}

draw_text :: (line : s64, format_string: string, args: .. Any) {
	text := tprint(format_string, ..args);
	text_width := prepare_text(hud_font, text);
    text_y := window_height - hud_font.character_height * line;
    draw_prepared_text(hud_font, 0, text_y, COLOR_LIGHT);
}

game_render_post :: () {
	for actors {
    	if it.actor_render_post it.actor_render_post(it, dt);;
    }

	draw_text(1, "Welcome to Game B");
	draw_text(2, "Bugs: %", bug_count);
	draw_text(4, "[TAB] Pause");
	draw_text(5, "[ENTER] Restart");
	draw_text(6, "[Arrows/WASD] Move");
	draw_text(7, "[Space] Dodge");
	draw_text(8, "[F2] Mute");

	if game_paused {
		text := "PAUSED";
		text_width := prepare_text(hud_font, text);
		text_x := (window_width - text_width) / 2;
	    text_y := window_height * 0.8;
	    draw_prepared_text(hud_font, text_x, xx text_y, COLOR_LIGHT);
	}

	if round_complete {
		text := "Round Complete - [ENTER] to restart";
		text_width := prepare_text(hud_font, text);
		text_x := (window_width - text_width) / 2;
	    text_y := window_height * 0.9;
	    draw_prepared_text(hud_font, text_x, xx text_y, COLOR_LIGHT);
	}
}

// actor.jai - Managed game actors
// Actor - an entity with game specific data wrapped around it
Actor :: struct {
	using entity : *Entity;
	type : ActorType;
	flags : ActorFlags;
	hostile_to : ActorType; // will attack this type

	actor_begin : ActorBeginFunc;
	actor_tick : ActorTickFunc;
	actor_render_pre : ActorRenderFunc;
	actor_render_post : ActorRenderFunc;

	direction := Vector2.{0,0};
	speed := Vector2.{1,1};
	hp := 0.0;
	max_hp := 100.;
	damage := 100.0;
	body_radius := 1.;
	attack_radius := 10.;
	attack_speed := 3.;
	attack_dt := 0.;

	dodge_duration := 0.25;
	dodge_dt := 0.;
	dodge_speed := 8.;

	trail_emitter : *Particle_Emitter;
}

ActorType :: enum_flags u8 {
	Hero 		:: 0x1;
	Bug 		:: 0x2;
	Corpse 		:: 0x4;
	Tile 		:: 0x8;
}

ActorFlags :: enum_flags u8 {
	Living :: 0x1;
	Dead :: 0x2;
}

ActorBeginFunc :: #type (actor : *Actor);
ActorTickFunc :: #type (actor : *Actor, dt : float);
ActorRenderFunc :: #type (actor : *Actor, dt : float);

actors : [..] *Actor;

spawn :: (actor_type : ActorType, pos := Vector2.{0,0}) -> *Actor{
	actor := New(Actor);
	actor.type = actor_type;
	
	if actor_type == {
		case .Hero; {
			actor.entity = init_entity(.Hero, pos=pos, size=Vector2.{64,64});
			actor.hostile_to |= .Bug;
			actor.flags |= .Living;
			actor.speed.x = 50;
			actor.speed.y = 50;
			actor.attack_speed = 1.;
			actor.attack_radius = 50;
			actor.damage = 50;

			actor.trail_emitter = spawn(.Dodge);
			actor.trail_emitter.enabled = false;

			actor.actor_begin = (actor : *Actor) {
				print("hero begin\n");
			}

			actor.actor_tick = (actor : *Actor, dt : float) {
				assert(actor.type & .Hero != 0);

				if actor.flags & .Dead return;

				// movement
				actor.direction.x = 0;
				actor.direction.y = 0;
			    if input_up {
			    	actor.direction.y += 1.;
			    }
			    if input_down {
			    	actor.direction.y -= 1.;
			    }
			    if input_right {
			    	actor.direction.x += 1.;
			    }
			    if input_left {
			    	actor.direction.x -= 1.;
			    }

			    // dodge
				actor.dodge_dt -= dt;
				if actor.dodge_dt < 0 {
					actor.dodge_dt = 0;
					actor.trail_emitter.enabled = false;
				}

				// dodge start
				if input_space && actor.dodge_dt <= 0. {
					actor.dodge_dt = actor.dodge_duration;
					actor.trail_emitter.enabled = true;
					sfx := play_sound(.Dodge);
					sfx.user_volume_scale = random_get_within_range(0.4, 0.5);
					sfx.rate_scale = random_get_within_range(1, 1.2);
				}
				dodge_magnitude := lerp(1, actor.dodge_speed, actor.dodge_dt / actor.dodge_duration);

				actor.position.x += actor.direction.x * actor.speed.x * dt * dodge_magnitude;
				actor.position.y += actor.direction.y * actor.speed.y * dt * dodge_magnitude;

				actor.trail_emitter.position = actor.position;
			    camera.position = *actor.position;

			    // attack
				actor.attack_dt += dt;
				if actor.attack_dt >= actor.attack_speed {
					actor.attack_dt = 0;

					//target query
					//@TODO fun optimization problem, maybe a binary space partition?
					for t : actors {
						if is_circle_overlap(actor.position, actor.attack_radius, t.position, t.body_radius) {
							attack(actor, t);
						}
					}
				}
			}

			actor.actor_render_post = (actor : *Actor, dt : float) {
				// attack circle
				radius := lerp(actor.attack_radius, 0, actor.attack_dt / actor.attack_speed);
				c := WHITE;
				center := coords_world_to_window(actor.position);
				r := get_window_aspect_scale() * radius;

				// inner circle
				c.w = 0.2;
				draw_circle(center, radius_outer=r, color=c);
				// outer circle
				c.w = 0.4;
				draw_circle(center, radius_outer=r, radius_inner=r-4, color=c);
			}
		}
		
		case .Bug; {
			actor.entity = init_entity(.Bug, pos=pos, size=Vector2.{64,64}, 
				frames=4, play_length=0.25);

			actor.hostile_to |= .Hero;
			actor.flags |= .Living;
			actor.speed = Vector2.{10,10};

			actor.actor_tick = (actor : *Actor, dt : float) {
				assert(actor.type & .Bug != 0);

				if actor.flags & .Dead return;

				dir := hero.position - actor.position;
				dir = normalize(dir) * actor.speed * dt;
				actor.position += dir;
			}
		}

		case .Corpse; {
			actor.entity = init_entity(.Corpse, pos=pos, size=Vector2.{64,64} );
		}

		case .Tile; {
			actor.entity = init_entity(.Tile_01, pos=pos, size=Vector2.{32,32} );
			actor.sprite.layer = -1;
			actor.sprite.tint = COLOR_DARK2;
		}
	}

	actor.hp = actor.max_hp;

	array_add(*actors, actor);

	if actor.actor_begin actor.actor_begin(actor);

	return actor;
}

destroy :: (actor : *Actor) {
	if actor.trail_emitter {
		destroy(actor.trail_emitter);
	}

	array_unordered_remove_by_value(*actors, actor);
	deinit_entity(actor.entity);
    free(actor);
}

respawn :: (actor : *Actor) {
	if (actor.flags & .Living) == 0 return;

	actor.flags &= ~.Dead;
	actor.hp = actor.max_hp;
	actor.sprite.tint = WHITE;
	sprite_play(*actor.sprite);
}

kill :: (actor : *Actor) {
	if actor.flags & .Dead return;
	if (actor.flags & .Living) == 0 return;

	actor.flags |= .Dead;
	actor.sprite.tint = COLOR_DARK4;
	sprite_reset(*actor.sprite);
	sprite_pause(*actor.sprite);

	spawn(.Death, actor.position);
	sfx := play_sound(.Death);
	sfx.user_volume_scale = random_get_within_range(0.3, 0.5);
	sfx.rate_scale = random_get_within_range(0.75, 1);

	if actor.type == {
		case .Hero; round_complete = true;

		case .Bug; {
			spawn(.Corpse, actor.position);
			destroy(actor);

			bug_count -= 1;
			if bug_count == 0 {
				round_complete = true;
				play_sound(.RoundComplete);
			}
		}
	}
}

damage :: (actor : *Actor, amount : float) {
	assert(amount > 0);

	actor.hp -= amount;
	actor.sprite.tint = lerp(RED, WHITE, actor.hp/actor.max_hp);

	sfx := play_sound(.Hit);
	sfx.user_volume_scale = random_get_within_range(0.3, 0.5);
	sfx.rate_scale = random_get_within_range(0.75, 1);

	if actor.hp <= 0 {
		kill(actor);
	}
}

attack :: (source : *Actor, target : *Actor) {
	if target.flags & .Dead return;
	if source.flags & .Dead return;
	if source.hostile_to & target.type == 0 return;

	// knockback
	dir := source.position - target.position;
	dir = normalize(dir) * 15.;
	target.position -= dir;

	damage(target, source.damage);
}


#load "engine.jai";
