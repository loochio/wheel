/* Game E prototype - 9 Sept 2025

Idea: Recusive level warping
Inspirations: Coccoon | Patrick's Parabox
*/

game_paused := false;
game_over := false;
input_up := false;
input_down := false;
input_right := false;
input_left := false;

game_init :: () {
	print("~~ Game Init ~~ \n");
	register_cmd("game_restart", (args: .. Any) { game_restart(); });
	game_begin();
}

game_deinit :: () {
	game_end();
	print("~~ Game Deinit ~~\n");
}

game_begin :: () {
	print("~~ Game Begin ~~\n");
	game_over = false;
	game_paused = false;

	w := world_init("level_01");
	world_init("b");

	for * worlds {
		if !is_valid(it) continue;
		world_begin(it);
	}
	world_spawn_hero(w);

	assert(active_world != null);
	assert(active_world.hero != null);
}

game_end :: () {
	print("~~ Game End ~~\n");

	for worlds {
		if !is_valid(*it) continue;
		world_deinit(*it);
	}
	active_world = null;
}

game_restart :: () {
	print("Game Restart\n");
	game_end();
	game_begin();
}

game_tick :: (dt : float) {
	if is_input_pressed(.TAB) toggle_pause();
	if is_input_pressed(.ENTER) game_restart();

	if game_paused  return;
    if game_over  return;

	input_up = is_input_down(87) || is_input_down(.ARROW_UP); //w
	input_down = is_input_down(83) || is_input_down(.ARROW_DOWN); //s
	input_left = is_input_down(65) || is_input_down(.ARROW_LEFT); //a
	input_right = is_input_down(68) || is_input_down(.ARROW_RIGHT); //d

	// tick all worlds for now
	//@OPTIMIZE we'll decide later if we want to selectively tick
	for * worlds {
		if !is_valid(it) continue;
		world_tick(it, dt);
	}
}


// ~~~ physics simulation ~~~
PHYSICS_ITERATIONS :: 1;
PHYSICS_SLEEP_THRESHOLD :: 0.0001;
PARTITION_CELL_SIZE :: 75.; // world units, needs to be large enough to cover a collider size
PARTITION_RANGE :: 1;

is_in_partition_range :: (a0 : *Actor, a1 : *Actor) -> bool {
	return abs(a0.partition_cell_x - a1.partition_cell_x) <= PARTITION_RANGE 
		&& abs(a0.partition_cell_y - a1.partition_cell_y) <= PARTITION_RANGE ;
}

get_partition_pos :: (cell_x : s64, cell_y : s64) -> Vector2 {
	return .{ 
		PARTITION_CELL_SIZE * (xx cell_x + 0.5), 
		PARTITION_CELL_SIZE * (xx cell_y + 0.5)
	};
}

get_partition_index_from_world_pos :: (pos : float) -> s64 {
	return xx (pos / PARTITION_CELL_SIZE);
}

pause_physics := false;

physics_step :: (using world : *World, dt : float) {
	if pause_physics return;

	// update pos
	for i : actors_head..actors_tail {
		a := *actors[i];
		if !is_valid(a) continue;

		if distance_squared(a.position, a.prev_position) < PHYSICS_SLEEP_THRESHOLD {
			a.body.asleep = true;
		}
		else {
			a.body.asleep = false;
			a.direction = normalize(a.position - a.prev_position);
		}

		a.prev_position = a.position;

		a.partition_cell_x = get_partition_index_from_world_pos(a.position.x);
		a.partition_cell_y = get_partition_index_from_world_pos(a.position.y);
	}

	// velocity, trigger overlaps 
	for i : actors_head..actors_tail {
		a := *actors[i];
		if !is_valid(a) continue;
		if !a.body.enabled continue;
		if a.body.type == .Static continue;

		a.position.x += a.velocity.x * dt;
		a.position.y += a.velocity.y * dt;
		drag := a.linear_drag * dt;
		if a.velocity.x > 0 {
			a.velocity.x = max(0., a.velocity.x - drag);
		}
		else if a.velocity.x < 0 {
			a.velocity.x = min(0., a.velocity.x + drag);
		}

		if a.velocity.y > 0 {
			a.velocity.y = max(0., a.velocity.y - drag);
		}
		else if a.velocity.y < 0 {
			a.velocity.y = min(0., a.velocity.y + drag);
		}
	}

	// trigger checks, damage
	/*
	for i : actors_head..actors_tail {
		a := *actors[i];
		if !is_valid(a) continue;
		if a.proc_onoverlap_damage == null continue;

		for j : actors_head..actors_tail {
			b := *actors[j];
			if !is_valid(b) continue;
			if a == b continue;
			if !is_in_partition_range(a, b) continue;

			if is_overlap(b.position, *b.body, a.position, *a.damage_collider) {
				a.proc_onoverlap_damage(a,b);
			}
		}
	}*/

	// collision resolution
	for 0..PHYSICS_ITERATIONS 
	{
		for i : actors_head..actors_tail {
			a := *actors[i];
			if !is_valid(a) continue;
			if !a.body.enabled continue;
			if a.body.asleep continue;
			if a.body.type != .Dynamic continue; 

			//@TODO factor in focused partition range (cells around Hero)

			for j : actors_head..actors_tail {
				b := *actors[j];
				if !is_valid(b) continue;
				if a == b continue;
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

					if a.proc_onhit a.proc_onhit(a,b);
					if b.proc_onhit b.proc_onhit(b,a);
				}
			}
		}
	}
}


toggle_pause :: () {
	game_paused = !game_paused;
	pause_physics = game_paused;
	play_sound(.Pause);
}

game_render :: () {
	world_render(active_world);

	//@TODO world
	//for live_emitters render_emitter(it);

	draw_text :: (line : s64, format_string: string, args: .. Any) {
		text := tprint(format_string, ..args);
		text_width := prepare_text(hud_font, text);
	    text_y := window_height - hud_font.character_height * line;
	    draw_prepared_text(hud_font, 0, text_y, G_WHITE);
	}
	draw_text(2, "[E] Pickup / [Q] Enter Warp");
	draw_text(3, "[Arrows/WASD] Move");
	draw_text(4, "World: %", active_world.name);

	draw_text(7, "[F5] Editor");
	draw_text(8, "[TAB] Pause");
	draw_text(9, "[ENTER] Restart");
	draw_text(10, "[F2] Mute");

	//actor count
	draw_actor_count :: true;
	if draw_actor_count {
		count := 0;
		for active_world.actors {
			if is_valid(*it) count += 1;
		}
		draw_text(11, "actors=%", count);
	}

	draw_border :: (color := G_YELLOW, thickness := 100.) {
		draw_square(.{0,window_height/2.}, .{thickness, xx window_height}, color);
		draw_square(.{window_width/2.,0}, .{xx window_width, thickness}, color);
		draw_square(.{window_width/2., xx window_height}, .{xx window_width, thickness}, color);
		draw_square(.{xx window_width, window_height/2.}, .{thickness, xx window_height}, color);
	}

	if game_paused {
		text := "PAUSED";
		text_width := prepare_text(hud_font, text);
		text_x := (window_width - text_width) / 2;
	    text_y := window_height * 0.95;
	    draw_prepared_text(hud_font, text_x, xx text_y, G_BLACK);
	}

	if game_over {
		text := "You are DEAD - [ENTER] respawn";
		text_width := prepare_text(hud_font, text);
		text_x := (window_width - text_width) / 2;
	    text_y := window_height * 0.8;
	    draw_prepared_text(hud_font, text_x, xx text_y, G_RED3);
	}

	debug_draw_pallette :: true;
	if debug_draw_pallette {
		draw_pallet();
	}
}

// ~~~ Worlds ~~~
World :: struct {
	using level : Level;
	flags : WorldFlags;
	actors : [MAX_ACTORS_PER_WORLD] Actor;
	actors_head := 0;
	actors_tail := 0;
	parent : *World; //@TODO not sure how we're structuring this relationship yet
	hero_spawn_index := 0;
	spawn_position : Vector2;
	hero : *Actor;
	exit_position : Vector2; // movable position where this exit pops to parent
	scale := Vector2.{0.15, 0.15}; // render scale for 1 layer of nesting
	world_transition_time := 0.;
}

WorldFlags :: enum_flags u8 {
	Initialized :: 1;
}

MAX_WORLDS :: 8;
worlds : [MAX_WORLDS] World;
MAX_ACTORS_PER_WORLD :: 4096;

active_world : *World;

world_init :: (level_name : string) -> *World {
	w : *World;
	for * worlds {
		if is_valid(it) continue;

		w = it;
		w.flags |= .Initialized;
		w.actors_head = 0;
		w.actors_tail = 0;
		w.hero_spawn_index = 0;
		w.hero = null;
		w.world_transition_time = 0.;
		w.parent = null;
		break;
	}
	assert(w != null);

	level_load(level_name, *w.level);
	print("World initialize: % [%]\n", w.name, w);
	return w;
}

is_valid ::(world : *World) -> bool {
	return world.flags & .Initialized != 0;
}

world_deinit :: (using world : *World) {
	level_reset(*level);
	flags = 0;

	for * actors {
		destroy(it);
	}
}

world_begin :: (world : *World) {
	assert(is_valid(world));
	for world.spawners {
		{//@CLEAN sanity check while bug hunting
			low, high := enum_range(ActorType);
			type := cast(s64)it.type;
			assert(type >= low, "%, index=%", type, it_index);
			assert(type <= high, "%, index=%", type, it_index);
		}
		
		a := spawn(world, it.type, it.position);
		assert(a != null);
	}
	assert(world.hero_spawn_points.count > 0);
	world.spawn_position = world.hero_spawn_points[world.hero_spawn_index];
}

world_spawn_hero :: (world : *World) {
	assert(world.hero == null);
	world.hero = spawn(world, .Hero, world.spawn_position);
	world_enter(world.hero, world);
}

get_world :: (name : string) -> *World{
	for * worlds {
		if !is_valid(it) continue;
		if it.name == name  return it;
	}
	print("failed to enter world [%]\n", name);
	return null;
}

world_warp :: (a : *Actor, world : *World, pos := Vector2.{}) {
	print("warping to world: %\n", world.name);
	assert(is_valid(world));
	assert(is_valid(a));
	active_world = world;

	if a.type == .Hero {
		active_world.hero = a;
		active_world.world_transition_time = .25;
	}
	move_actor_to_world(a, active_world, pos);
}

world_enter :: (a : *Actor, world : *World) {
	pos := Vector2.{};
	for world.actors {
		if !is_valid(*it) continue;

		if it.type == .WorldExit {
			pos = it.position;
			break;
		}
	}
	world_warp(a, world, pos);
}

world_exit :: (a : *Actor) {
	assert(a != null);
	assert(a.world.parent != null);

	world := a.world.parent;
	pos := Vector2.{};
	for world.actors {
		if !is_valid(*it) continue;

		if it.type == .WorldEntrance {
			pos = it.position;
			break;
		}
	}
	world_warp(a, world, pos);
}

world_tick :: (using world : *World, dt : float) {
	assert(is_valid(world));

	//@TODO this only works for entrace, need to do somethign for exit
	if world_transition_time > 0 {
		//print("warping... ");
		world_transition_time -= dt;

		if world_transition_time <= 0 {
			world_transition_time = 0;
		}
		return;
	}

	physics_step(world, dt);

    for i : actors_head..actors_tail {
		a := *actors[i];
    	if !is_valid(a) continue;

    	if (a.proc_tick) {
    		// kind of sloppy that we have to check this but code below might be invalid 
    		if game_over return;

    		a.proc_tick(a, dt);
    	}

    	a.sprite.flipped = a.direction.x < 0;
		sprite_tick(*a.sprite, dt);
    	
    	a.lifetime_dt += dt;
		if a.lifetime > 0 && a.lifetime_dt >= a.lifetime {
			if a.proc_onlifetime_expired
				a.proc_onlifetime_expired(a);

			print("LIFETIME EXPIRATION type=%\n", a.type);
			destroy(a);
		}

    	if a.marker {
    		assert(xx(a.flags & .Pickupable));
			a.marker.sprite.visible = false;

			//@OPTIMIZE use spatial partition 
			//@TODO could generalize this to all actors
			// but keeping to the Hero for speed
			h := active_world.hero;
			assert(h != null);
			holding := is_holding_item(h);
			if !holding && is_overlap(a.position, *a.body, h.position, *h.interact_collider){
				a.marker.sprite.visible = true;
			}
		}

		for child : a.children {
			child.position = a.position;
			child.position += child.relative_position;
		}
    }
}

world_render :: (using world : *World, world_origin := Vector2.{0,0}, world_scale := Vector2.{1,1}) {
	assert(is_valid(world), "%", world.name);

	//@TODO get world scale by level of nesting

	// sprite rendering, sorted by position.y
	sorted_actors : [..] *Actor;

	for i : actors_head..actors_tail {
		a := *actors[i];
		if !is_valid(a) continue;

		if ENABLE_FRUSTRUM_CULLING
		{
			//skip entities not in view
			//@TODO prob not precise with all of sprite's variables
			ep := coords_world_to_window(a.position);
			ew := a.sprite.size.x;
			eh := a.sprite.size.y;
			if ep.x < -ew || ep.x > (window_width+ew) || ep.y < -eh || ep.y > (window_height+eh) 
				continue;
		}
		
		idx := 0;
		for sorted_actors {
			if a.sprite.layer > it.sprite.layer {
				idx += 1;
				continue;
			}
			if a.sprite.layer < it.sprite.layer {
				break;
			}
			// factor in relative offset if attached to parent
			ya := a.position.y - a.relative_position.y;
			yb := it.position.y - it.relative_position.y; 
			if ya < yb {
				idx += 1;
				continue;
			}
		}
		array_insert_at(*sorted_actors, a, idx);
	}

	wscale := world_scale;
	for a : sorted_actors {
		assert(is_valid(a));
		//render_sprite(*a.sprite, a.position, a.scale);
		p := a.position * wscale + world_origin;
		render_sprite(*a.sprite, p, wscale);

		if (a.proc_render) 
			a.proc_render(a, dt);
	}
	
	if sorted_actors.data != null
		array_reset(*sorted_actors);
}

move_actor_to_world :: (actor : *Actor, world : *World, pos := Vector2.{}) {
	if actor.world == world {
		print("attempting to reenter world=% with actor=% flags=%\n", world.name, actor.type, actor.flags);
		return;
	}

	print("attemping move world=% : [%] % \n", world.name, actor, actor.type);

	assert(actor.world != world);
	a := init_actor(world);
	memcpy(a, actor, size_of(Actor));
	deinit_actor(actor);

	// we need to reset the world bc it gets overwritten with memcpy()
	a.world = world;
	a.position = pos;

	//@TODO children
	//@TODO what about markers?

	print("post move world=% : [%] % a.world=% a.flags=%\n", world.name, a, a.type, a.world.name, a.flags);
}

// Holding World data for spawning actors
Level :: struct {
	name : string;
	spawners : [..] ActorSpawner;
	hero_spawn_points : [..] Vector2;
}

ActorSpawner :: struct {
	type : ActorType;
	position : Vector2;
}

// There's a simple enum serialization example in how_to/013_enums.jai
level_save :: (level : *Level) {
	path := tprint("levels/%.level", level.name);
	builder: String_Builder;
	init_string_builder(*builder);

	// level name
	name_len := cast(*u8)*level.name.count;
	append(*builder, name_len, size_of(s64));
	append(*builder, level.name);

	{ // level spawners
		count := cast(*u8)*level.spawners.count;
		append(*builder, count, size_of(s64));
		for * level.spawners {
			data := cast(*u8)it;
			append(*builder, data, size_of(ActorSpawner));
		}
	}
	
	{ // hero spawn points
		count := cast(*u8)*level.hero_spawn_points.count;
		append(*builder, count, size_of(s64));
		for * level.hero_spawn_points {
			data := cast(*u8)it;
			append(*builder, data, size_of(Vector2));
		}
	}

	write_entire_file(path, *builder);
	reset(*builder);
	print("Saved %\n", path);
}

level_load :: (name : string, level : *Level) -> bool {
	path := tprint("levels/%.level", name);
	buffer, success := read_entire_file(path);

	if !success {
		print("Failed to load level: %\n", path);
		return false;
	}
	//defer free(buffer); @CLEAN leak

	// Level should have been freed before hand
	assert(level.name.count == 0, "%", level.name); //@CLEAN
	assert(level.spawners.count == 0 && level.spawners.data == null);
	assert(level.hero_spawn_points.count == 0 && level.hero_spawn_points.data == null);

	// name
	name_len := 0;
	consume_u8_and_length(*buffer, cast(*u8)*name_len, size_of(s64));
	level.name = alloc_string(name_len);
	consume_u8_and_length(*buffer, level.name.data, name_len);

 	// spawners
	spawner_len := 0;
	consume_u8_and_length(*buffer, cast(*u8)*spawner_len, size_of(s64));
	assert(level.spawners.count == 0);
	for 0..spawner_len-1 {
		spawner := array_add(*level.spawners);
		consume_u8_and_length(*buffer, cast(*u8)spawner, size_of(ActorSpawner));

		low, high := enum_range(ActorType);
		type : s64 = xx spawner.type;
		assert(type >= low, "%", type);
		assert(type <= high, "%", type);
	}

	// hero spawn points
	points := 0;
	consume_u8_and_length(*buffer, cast(*u8)*points, size_of(s64));
	assert(level.hero_spawn_points.count == 0);
	for 0..points-1 {
		p := array_add(*level.hero_spawn_points);
		consume_u8_and_length(*buffer, cast(*u8)p, size_of(Vector2));
	}
	
	print("LOAD attempt: name=% | spawner_len=% | hero_points=%\n", level.name, spawner_len, points);
	return true;
}

level_reset :: (level : *Level) {
	assert(level.name.count > 0);
	string_reset(*level.name);

	assert(level.spawners.data != null);
	array_reset(*level.spawners);

	assert(level.hero_spawn_points.data != null);
	array_reset(*level.hero_spawn_points);
}

// ~~~ end Level ~~~

Actor :: struct {
	type := ActorType.EMPTY;
	flags : ActorFlags;
	world : *World;
	child_world : *World;

	proc_begin : ActorProc;
	proc_tick : ActorProc_Tick;
	proc_render : ActorProc_Tick;

	proc_on_interact : ActorProc_Overlap;
	proc_on_dropped : ActorProc;
	proc_on_pickup : ActorProc;

	sprite : Sprite;

	position : Vector2;
	prev_position : Vector2;
	partition_cell_x := 0;
	partition_cell_y := 0;

	direction : Vector2;
	velocity : Vector2;

	body : Collider;
	proc_onhit : ActorProc_Overlap;
	linear_drag := 800; 	// linear reduction in velocity on each tick
	bounce := 0.5; 			// amount we bounce off a collision
	scale := Vector2.{1,1}; //@TODO do we use this?

	speed := Vector2.{1,1};
	//hp := 0.; @CLEAN
	//max_hp := 1.;
	//damage := 0.;
	//damage_type := DamageType.Normal;
	//damaged_by : DamageType;

	//damage_collider : Collider;
	//proc_onoverlap_damage : ActorProc_Overlap;

	interact_collider : Collider;
	proc_onoverlap_interact : ActorProc_Overlap;

	lifetime := -1.;
	lifetime_dt := 0.;
	proc_onlifetime_expired : ActorProc;

	held_item : *Actor;

 	//@TODO not sure about this, we just want to display a sprite
 	//@TODO just attach this as a child
	marker : *Actor;

	children : [..]*Actor;
	parent : *Actor;
	relative_position : Vector2;
}

ActorType :: enum s64 #specified {
	EMPTY 		:: -1; // should never be serialized, using for world.actor mem

	Hero		:: 0;
	Marker		:: 1;
	Tile 		:: 2;
	Tile_Red 	:: 3;
	WorldEntrance :: 4;
	WorldExit 	:: 5; // warps to the parent world
	Key 		:: 6;
}

ActorFlags :: enum_flags s64 {
	Initialized		:: 1;
	Spawnable		:: 1<<1; //@TODO not used?

	CanPickup		:: 1<<19;
	Pickupable		:: 1<<20;
	BlockWarping	:: 1<<21; // VERY IMPORTANT for exits or else the game logically doesn't make sense
}


ActorProc :: #type (actor : *Actor);
ActorProc_Tick :: #type (actor : *Actor, dt : float);
ActorProc_Overlap :: #type (a0 : *Actor, a1 : *Actor);

is_valid :: (actor : *Actor) -> bool{
	return actor.type != .EMPTY && actor.flags & .Initialized != 0;
}

init_actor :: (world : *World) -> *Actor{
	// find available memory in our world
	a : *Actor;
	while a == null {
		//reached the end of our static allocs
		//@TODO I'm not sure what I want to do here yet
		assert(world.actors_tail < MAX_ACTORS_PER_WORLD);
		a = *world.actors[world.actors_tail];
		world.actors_tail += 1;

		if is_valid(a) {
			continue;
		}

		a.world = world;
		a.flags |= .Initialized;
		break;
	}
	assert(a != null);
	return a;
}

deinit_actor :: (a : *Actor) {
	a.type = .EMPTY;
	a.flags = 0;
}

spawn :: (world : *World, type : ActorType, pos := Vector2.{0,0}) -> *Actor{
	a := init_actor(world);
	a.type = type;
	a.sprite = get_actor_sprite(a.type);
	a.position = pos;

	//@TODO this is an error prone list of variables to reset
	a.lifetime = -1;
	a.lifetime_dt = 0.;
	
	if a.type == {
		case .Hero; {
			a.speed = .{50,50};

			a.body.type = .Dynamic;
			a.body.size = .{12,12};
			a.body.is_a = .Pawn | .Hero;
			a.body.collides_with = .Wall | .Pawn;

			a.interact_collider.type = .Trigger;
			a.interact_collider.size = .{22,22};
			a.interact_collider.is_a = .Pawn;
			a.interact_collider.collides_with = .Pawn;

			a.proc_tick = (a : *Actor, dt : float) {
				assert(a.world == active_world, "world=%, active=%", a.world.name, active_world.name);
				assert(a.type == .Hero);

				// movement
				dv : Vector2;
			    if input_up  dv.y += 1.;
			    if input_down dv.y -= 1.;
			    if input_right dv.x += 1.;
			    if input_left dv.x -= 1.;

				a.position.x += dv.x * a.speed.x * dt;
				a.position.y += dv.y * a.speed.y * dt;

				// cam lerp 
				//@TODO needs delta time calc
				dist := distance(camera.position, *a.position);
				if dist > 0.1 {
				    camera.position = lerp(camera.position, *a.position, 0.01);
				}
				else {
					camera.position = *a.position;
				}

			    // item pickups
			    if is_input_pressed(69) { //E
			    	if a.held_item {
			    		item_drop(a);
			    	}
			    	else
			    	{
			    		w := a.world;
			    		for i : w.actors_head..w.actors_tail {
							b := *w.actors[i];
				    		if !is_valid(b) continue;
				    		if b.flags & .Pickupable == 0 continue;
				    		if !is_in_partition_range(a, b) continue;

				    		if is_overlap(a.position, *a.interact_collider, b.position, *b.body) {
				    			item_pickup(b, a);

				    			// pickup our first one
				    			//@TODO refine this to base on direction
				    			break;
				    		}
				    	}
			    	}
		    	}
			    // Interact
		    	if is_input_pressed(81) { //Q
					w := a.world;
		    		for i : w.actors_head..w.actors_tail {
						b := *w.actors[i];
			    		if !is_valid(b) continue;
			    		if b.flags & .Pickupable == 0 continue;
			    		if !is_in_partition_range(a, b) continue;

			    		if is_overlap(a.position, *a.interact_collider, b.position, *b.body) {
			    			interact(b, a);
			    			break;
			    		}
			    	}
		    	}
			}
		}

		case .WorldEntrance; {
			a.flags |= .Pickupable;
			a.body.type = .Dynamic;
			a.body.size = .{8,8};
			a.body.is_a = .Pawn;
			a.body.collides_with = .Pawn | .Wall;
			//a.sprite.visible = false;

			// world mapped to b.level
			//@TODO this info should come from the level spawner
			a.child_world = get_world("b");
			a.child_world.parent = a.world;

			a.proc_on_interact = (a : *Actor, interactor : *Actor) {
				print("% interacted with %\n", interactor.type, a.type);
				world_enter(interactor, a.child_world);
			}

			a.proc_render = (a : *Actor, dt : float) {
				//@TODO scale based on how deep this world is nested

				w := a.child_world;
				assert(is_valid(w));
				w.scale = .{0.15,0.15};
				if a.world.world_transition_time > 0 {
					s := lerp(1., 0.15, a.world.world_transition_time/1.);
					w.scale.x = s;
					w.scale.y = s;
				}
				pos := a.position - (w.exit_position*w.scale);

				viewport := coords_world_to_window(a.position);
				size := 32.;
				x0 : s32 = cast(s32)(viewport.x-size);
				y0 : s32 = cast(s32)(viewport.y-size);
				x1 : s32 = cast(s32)(viewport.x+size);
				y1 : s32 = cast(s32)(viewport.y+size);
				draw_box(.{viewport.x, viewport.y, size*2, size*2}, G_GREEN3, 8);
				set_scissor(x0,y0,x1,y1);
				world_render(w, pos, w.scale);
				clear_scissor();
			}
		}

		case .WorldExit; {
			a.flags |= .Pickupable | .BlockWarping;
			a.body.type = .Dynamic;
			a.body.size = .{8,8};
			a.body.is_a = .Pawn;
			a.body.collides_with = .Pawn | .Wall;

			a.proc_tick = (a : *Actor, dt : float) {
				a.world.exit_position = a.position;
			}

			a.proc_on_interact = (a : *Actor, interactor : *Actor) {
				print("% interacted with %\n", interactor.type, a.type);
				world_exit(interactor);
			}

			a.proc_render = (a : *Actor, dt : float) {
				//p := coords_world_to_window(a.position);
				//r := scalar_world_to_window(8.); //@TODO collider size?
				//draw_circle(p, r, color=GREEN);
			}
		}

		case .Key; {
			a.flags |= .Pickupable;
			a.body.type = .Dynamic;
			a.body.size = .{8,8};
			a.body.is_a = .Pawn;
			a.body.collides_with = .Pawn | .Wall;
		}

		case .Tile; #through;
		case .Tile_Red; { a.sprite.layer = -100;}
	}

	if a.flags & .Pickupable {
		a.marker = spawn(a.world, .Marker);
		attach(a, a.marker, .{0,20});
	}

	if a.proc_begin a.proc_begin(a);

	return a;
}

destroy :: (a : *Actor) {
	deinit_actor(a);
	a.world = null;
	a.child_world = null;

	a.proc_begin = null;
	a.proc_tick = null;
	a.proc_render = null;

	a.proc_on_interact = null;
	a.proc_on_dropped = null;
	a.proc_on_pickup = null;
	a.proc_onoverlap_interact = null;
	a.proc_onlifetime_expired = null;

	a.position = .{0,0};
	a.relative_position = .{0,0};
	a.prev_position = .{0,0};
	a.direction = .{0,0};
	a.velocity = .{0,0};

	collider_reset(*a.body);
	collider_reset(*a.interact_collider);

	a.held_item = null;
	a.parent = null;

	//if a.children.data != null @CLEAN
	array_reset_keeping_memory(*a.children);

	if a.marker {
		destroy(a.marker);
		a.marker = null;
	}

	//@TODO is this a way to reinitialize the entire Actor?
	//a = Actor.{};
}


get_actor_tid :: (type : ActorType) -> TextureID {
	if type== {
		case .Hero; 			return TextureID.Hero;
		case .Tile;				return TextureID.Tile_01;
		case .Tile_Red;			return TextureID.Tile_Magma;
		case .Marker; 			return TextureID.Marker;
		case .WorldEntrance; 	return TextureID.Entrance;
		case .WorldExit; 		return TextureID.Exit;
		case .Key; 				return TextureID.ManaGem;
	}
	assert(false, "%", type);
	return .COUNT;
}

get_actor_sprite :: (type : ActorType) -> *Sprite {
	tid := get_actor_tid(type);
	return get_sprite(tid);
}

attach :: (parent : *Actor, child : *Actor, offset := Vector2.{0,0}, keep_body_enabled := false) {
	child.parent = parent;
	child.relative_position = offset;
	child.body.enabled = keep_body_enabled;
	array_add(*parent.children, child);
}

detach :: (child : *Actor) {
	assert(child != null);
	assert(child.parent != null);
	assert(child.parent.children.count > 0);

	child.position -= child.relative_position;
	child.relative_position = .{0,0};
	array_unordered_remove_by_value(*child.parent.children, child);
	child.parent = null;
}

is_holding_item :: (actor : *Actor) -> bool {
	return actor.held_item != null;
}

item_pickup :: (item : *Actor, owner : *Actor) {
	assert(item != null);
	assert(owner != null);

	if is_holding_item(owner)
		item_drop(owner);

	assert(owner.held_item == null);
	owner.held_item = item;
	attach(owner, item, .{0,20});

	if item.proc_on_pickup 
		item.proc_on_pickup(item);

	sfx := play_sound(.PickupStart);
	if sfx {
		sfx.user_volume_scale = random_get_within_range(0.15, 0.2);
		sfx.rate_scale = random_get_within_range(0.7, 0.8); 
	}
	
}

hero_throw_strength := 375.;

item_drop :: (owner : *Actor) {
	assert(owner != null);

	if !is_holding_item(owner) return;

	item := owner.held_item;
	if item.proc_on_dropped 
		item.proc_on_dropped(item);

	// throw if moving
	//@TODO prob a more clever math to find if we're moving
	if length_squared(owner.position - owner.prev_position) > 0 {
		item.velocity = owner.direction * hero_throw_strength;

		sfx := play_sound(.PickupThrow);
		if sfx {
			sfx.user_volume_scale = random_get_within_range(0.15, 0.2);
			sfx.rate_scale = random_get_within_range(0.7, 0.8); 
		}
	}
	else
	{
		sfx := play_sound(.PickupDrop);
		if sfx {
			sfx.user_volume_scale = random_get_within_range(0.15, 0.2);
			sfx.rate_scale = random_get_within_range(0.6, 0.7); 
		}
	}

	detach(item);
	item.body.enabled = true;
	owner.held_item = null;
}

interact :: (a : *Actor, interactor : *Actor) {
	assert(a != null);
	assert(interactor != null);
	if a.proc_on_interact 
		a.proc_on_interact(a, interactor);
}

#load "engine.jai";
