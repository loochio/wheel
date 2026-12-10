/* Game D prototype - 5 Sept 2025

1 Sept 2025
Idea: bomber man, different bomb elements, time travel adventure (metroid-time-ia)
walls blocked by different stone types

3 Sept 2025
Games I was thinking about
Zelda: Link To The Past, Animal Well, Hollow Knight, Chrono Trigger
Zelda: OOT, Zelda (og NES), Binding of Isaas, Outer Wilds

4 Sept 2025
Throwing stuff is the fun focus

Level Design coming online.
Level 0 - [Year 100 AC, future] Ruins -> find Green Portal (portals always link to 1 crystal)
Level 1 - [Year 100 BC, past] Town, spawn at the Green Crystal around lab, 
	Green Crystal responsible for The Calamity at Year 0.

5 Sept 2025
New version due to refactoring out engine entities, merging with actors

7 Sept 2025
Level editor, needs a concept of World, ActorSpawners, serializing a level file
*/

game_paused := false;
game_over := false;
game_level : Level;

hero : *Actor;
input_up := false;
input_down := false;
input_right := false;
input_left := false;

bgm_0 : Sound_Data;

game_init :: (level : string) {
	print("~~ Game init ~~ level=%\n", level);
	register_cmd("game_restart", (args: .. Any) { game_restart(); });

	game_level = .{};
	level_load(level, *game_level);

	game_begin();
}

game_deinit :: () {
	print("~~ Game Deinit ~~ level=%\n", game_level.name);
	game_teardown();

	//@TODO unregister game specific cmd
	//unregister_cmd()
}

game_begin :: () {
	assert(game_level.name != "");
	
	game_over = false;
	game_paused = false;
	reset_spawner();

	level_begin_play(*game_level);
	assert(hero != null);
}

game_teardown :: () {
	print("Game Teardown\n");

	for * actors {
		destroy(it);
	}
	hero = null;

	//@TODO move this to engine.jai
	//stop_stream_abruptly(*bgm_0);
	music_stream = null;

	for live_emitters {
		destroy(it);
	}
	array_reset(*live_emitters);
}

game_restart :: () {
	print("Game Restart\n");
	game_teardown();
	game_begin();
}

game_tick :: (dt : float) {
	if is_input_pressed(.TAB) toggle_pause();
	if is_input_pressed(.ENTER) game_restart();

	if game_paused  return;
    if game_over  return;

    assert(hero != null);
	input_up = is_input_down(87) || is_input_down(.ARROW_UP); //w
	input_down = is_input_down(83) || is_input_down(.ARROW_DOWN); //s
	input_left = is_input_down(65) || is_input_down(.ARROW_LEFT); //a
	input_right = is_input_down(68) || is_input_down(.ARROW_RIGHT); //d

	// moved out of engine for tick consistency
	for live_emitters { tick_emitter(it, dt); }

	physics_step(dt);
    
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
    	
    	a.skill_cooldown_dt = max(0., a.skill_cooldown_dt - dt);
    	
    	a.lifetime_dt += dt;
		if a.lifetime > 0 && a.lifetime_dt >= a.lifetime {
			if a.proc_onlifetime_expired
				a.proc_onlifetime_expired(a);

			destroy(a);
		}

    	if a.marker {
    		assert(xx(a.flags & .Pickupable));
			a.marker.sprite.visible = false;

			//@OPTIMIZE use spatial partition 
			//@TODO could generalize this to all actors
			// but keeping to the Hero for speed
			holding := is_holding_item(hero);
			if !holding && is_overlap(a.position, *a.body, hero.position, *hero.interact_collider){
				a.marker.sprite.visible = true;
			}
		}

		for child : a.children {
			child.position = a.position;
			child.position += child.relative_position;
		}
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

physics_step :: (dt : float) {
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

	// trigger checks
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
	}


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
	for i : actors_head..actors_tail {
		a := *actors[i];
		if a.proc_render_pre
			a.proc_render_pre(a, dt);
	}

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

	for sorted_actors {
		assert(is_valid(it));
		render_sprite(*it.sprite, it.position, it.scale);
	}
	array_reset(*sorted_actors);

	for live_emitters render_emitter(it);

	for i : actors_head..actors_tail {
		a := *actors[i];
		if (a.proc_render_post) 
			a.proc_render_post(a, dt);
	}

	draw_text :: (line : s64, format_string: string, args: .. Any) {
		text := tprint(format_string, ..args);
		text_width := prepare_text(hud_font, text);
	    text_y := window_height - hud_font.character_height * line;
	    draw_prepared_text(hud_font, 0, text_y, G_WHITE);
	}
	draw_text(1, "HP: % / %", hero.hp, hero.max_hp);
	draw_text(2, "Mana: % / %", hero.mana, hero.max_mana);
	draw_text(3, "[Q] Skill: % / CD=%", hero.skill, formatFloat(hero.skill_cooldown_dt, trailing_width=2));
	draw_text(4, "[E] Pickup");

	draw_text(6, "[Arrows/WASD] Move");

	draw_text(8, "[TAB] Pause");
	draw_text(9, "[ENTER] Restart");
	draw_text(10, "[F2] Mute");
	draw_text(11, "[F5] Editor");

	//actor count
	draw_actor_count :: true;
	if draw_actor_count {
		count := 0;
		for actors {
			if is_valid(*it) count += 1;
		}
		draw_text(12, "actors=%", count);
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

	if debug_colliders {
		for i : actors_head..actors_tail {
			a := *actors[i];
			draw_collider(a.position, *a.body);
			draw_collider(a.position, *a.interact_collider);
			draw_collider(a.position, *a.damage_collider);
		}
	}
	debug_partitions :: false;
	if debug_partitions {
		for x : 0..20 {
			for y: 0..20 {
				pworld := get_partition_pos(x,y);
				pwin := coords_world_to_window(pworld); 
				box := BoxFloat.{ pwin.x, pwin.y, PARTITION_CELL_SIZE, PARTITION_CELL_SIZE };
				draw_box(box, RED);
			}
		}

		//for * actors { @CLEAN
		for i : actors_head..actors_tail {
			a := *actors[i];
			if !is_valid(a) continue;

			if a.type & .Hero == 0 continue;

			pworld := get_partition_pos(a.partition_cell_x, a.partition_cell_y);
			pwin := coords_world_to_window(pworld); 
			box := BoxFloat.{ pwin.x, pwin.y, PARTITION_CELL_SIZE, PARTITION_CELL_SIZE };
			draw_box(box, YELLOW);
		}
	}
}

Actor :: struct {
	type : ActorType;
	flags : ActorFlags;

	proc_begin : ActorProc;
	proc_tick : ActorProc_Tick;
	proc_ondropped : ActorProc;
	proc_on_pickup : ActorProc;
	proc_ondeath : ActorProc;
	proc_render_pre : ActorProc_Tick; //@CLEAN needed?
	proc_render_post : ActorProc_Tick; //@CLEAN needed?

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
	scale := Vector2.{1,1}; //@CLEAN do we use this?

	speed := Vector2.{1,1};
	hp := 0.;
	max_hp := 1.;
	damage := 0.;
	damage_type := DamageType.Normal;
	damaged_by : DamageType;
	//damage_invicibility_dt //@TODO iframes?

	damage_collider : Collider;
	proc_onoverlap_damage : ActorProc_Overlap;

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

	mana := 0;
	max_mana := 3;
	skill : ActorSkill;
	skill_cooldown_dt := 0.;
	//owned_skills : ActorSkill; //@TODO inventory
}

ActorType :: enum s64 {
	Hero;
	Bug;
	Corpse;
	Bomb;
	Stone;
	StoneDust;
	Obsidian;
	Bush;
	ManaGem;
	Pebble;

	// tiles
	Tile;
	Tile_Magma;

	// util
	Marker;
}

ActorFlags :: enum_flags s64 {
	Initialized		:: 1;

	Dead 			:: 1<<16;
	Static 			:: 1<<17;
	Invulnerable	:: 1<<18;
	CanPickup		:: 1<<19;
	Pickupable		:: 1<<20;
}

DamageType :: enum_flags u32 {
	Normal 		:: 1;
	Explosion 	:: 1<<1;
	Fire 		:: 1<<2;
}


ActorSkill :: enum_flags u32 {
	BombGlove;
	BombCharge;
	BugGun;
	SlingShot;

	//COUNT; //@TODO there's language feature that gives us this COUNT
}

ActorProc :: #type (actor : *Actor);
ActorProc_Tick :: #type (actor : *Actor, dt : float);
ActorProc_Overlap :: #type (a0 : *Actor, a1 : *Actor);

//@TODO move to world
MAX_ACTORS :: 4096;
actors : [MAX_ACTORS] Actor;

// Keep track of our next open index for spawning
actors_head := 0;
actors_tail := 0;

reset_spawner :: () {
	actors_head = 0;
	actors_tail = 0;
}

is_valid :: (actor : *Actor) -> bool{
	return actor.flags & .Initialized != 0;
}

destroy :: (a : *Actor) {
	a.flags = 0;
	a.type = 0;
	a.proc_begin = null;
	a.proc_tick = null;
	a.proc_ondropped = null;
	a.proc_on_pickup = null;
	a.proc_ondeath = null;
	a.proc_render_pre = null;
	a.proc_render_post = null;
	a.proc_onoverlap_damage = null;
	a.proc_onoverlap_interact = null;
	a.proc_onlifetime_expired = null;

	a.position = .{0,0};
	a.relative_position = .{0,0};
	a.prev_position = .{0,0};
	a.direction = .{0,0};
	a.velocity = .{0,0};

	collider_reset(*a.body);
	collider_reset(*a.damage_collider);
	collider_reset(*a.interact_collider);

	a.held_item = null;
	a.parent = null;
	//assert(a.children.data != null); @CLEAN not sure if needed?
	array_reset(*a.children);

	if a.marker {
		destroy(a.marker);
		a.marker = null;
	}

	//@TODO is this a way to reinitialize the entire Actor?
	//a = Actor.{};
}

spawn :: (type : ActorType, pos := Vector2.{0,0}) -> *Actor{
	// find an available slot
	a : *Actor;
	while a == null {
		actors_tail += 1;

		//reached the end of our static allocs
		//@TODO I'm not sure what I want to do here yet
		assert(actors_tail < MAX_ACTORS);

		a = *actors[actors_tail];

		if is_valid(a) continue;

		a.flags |= .Initialized;
		break;
	}

	a.type = type;
	a.sprite = get_actor_sprite(a.type);
	a.position = pos;

	//@TODO this is an error prone list of variables to reset
	a.lifetime = -1;
	a.lifetime_dt = 0.;
	a.skill_cooldown_dt = 0.;

	a.proc_onhit = onhit_damage_by_velocity;
	
	if a.type == {
		case .Hero; {
			assert(hero == null);
			hero = a;

			a.speed = .{50,50};
			a.max_hp = 3;
			a.damage = 0;
			a.damaged_by = .Normal;

			a.body.type = .Dynamic;
			a.body.size = .{12,12};
			a.body.is_a = .Pawn | .Hero;
			a.body.collides_with = .Wall | .Pawn;

			a.interact_collider.type = .Trigger;
			a.interact_collider.size = .{22,22};
			a.interact_collider.is_a = .Pawn;
			a.interact_collider.collides_with = .Pawn;

			a.skill = .BombGlove;

			a.proc_tick = (a : *Actor, dt : float) {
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
			    //if is_input_pressed(.SPACEBAR) {
			    if is_input_pressed(69) { //E @CLEAN
			    	if a.held_item {
			    		item_drop(a);
			    	}
			    	else
			    	{
			    		for i : actors_head..actors_tail {
							b := *actors[i];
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

		    	// skills
		    	//if is_input_pressed(69) { //E
		    	if is_input_pressed(81) { //Q
		    		use_skill(a);
		    	}

		    	// skill switch
		    	if is_input_pressed(49) { //1
		    		a.skill = .BombGlove;
		    	}
		    	else if is_input_pressed(50) { //1
		    		a.skill = .BombCharge;
		    	}
		    	else if is_input_pressed(51) { //2
		    		a.skill = .BugGun;
		    	}
		    	else if is_input_pressed(52) { //3
		    		a.skill = .SlingShot;
		    	}
			}

			a.proc_ondeath = (a : *Actor) {
				game_over = true;
				spawn(.Corpse, a.position);
			}
		}
		
		case .Bug; {
			a.flags |= .Pickupable;
			a.max_hp = 1;
			a.damaged_by = .Normal;
			a.speed = Vector2.{10,10};

			a.body.type = .Dynamic;
			a.body.size = .{8,8};
			a.body.is_a = .Pawn;
			a.body.collides_with = .Pawn | .Wall;

			a.proc_ondeath = (a : *Actor) {
				pos := a.position;
				pos.x = random_get_within_range(pos.x -10, pos.x + 10);
				pos.y = random_get_within_range(pos.y -10, pos.y + 10);
				spawn(.ManaGem, pos);
				corpse := spawn(.Corpse, a.position);
				corpse.velocity = a.velocity;
			}
		}

		case .Corpse; {
			a.flags |= .Invulnerable | .Pickupable;
			a.body.type = .Dynamic;
			a.body.size = .{8,8};
			a.body.is_a = .Pawn;
			a.body.collides_with = .Pawn | .Wall;
		}

		case .Bomb; {
			a.flags |= .Pickupable;
			a.damage = 1;
			a.damage_collider.type = .Trigger;
			a.damage_type |= .Explosion;
			a.damage_collider.size = .{50,50};
			a.damage_collider.collides_with = .Pawn | .Wall;

			a.body.type = .Dynamic;
			a.body.size = .{16,16};
			a.body.is_a = .Pawn;
			a.body.collides_with = .Pawn | .Wall;

			a.proc_ondropped = (a : *Actor) {
				a.lifetime = 3;
				a.lifetime_dt = 0;
			}

			a.proc_onlifetime_expired = (a : *Actor) {
				if a.parent {
					detach(a);
				}
				
				damage_all_overlapping(a);
				spawn(.Explosion, a.position);

				sfx := play_sound(.Death);
				sfx.user_volume_scale = random_get_within_range(0.3, 0.5);
				sfx.rate_scale = random_get_within_range(0.75, 1);
			}

			a.proc_tick = (a : *Actor, dt : float) {
				if a.lifetime > 0 {
					a.sprite.tint = lerp(G_WHITE, G_RED, a.lifetime_dt/a.lifetime);
				}
			}
		}

		case .Stone; {
			a.flags |= .Static;
			a.damaged_by = .Explosion;
			a.max_hp = 1;

			a.body.type = .Static;
			a.body.size = .{16,16};
			a.body.is_a = .Wall;
			a.body.collides_with = .Pawn;

			a.proc_ondeath = (a : *Actor) {
				spawn(.StoneDust, a.position);
				spawn(.Explosion, a.position);
			}
		}
		case .StoneDust; {
			a.flags |= .Invulnerable;
			a.sprite.layer = -5;
			a.body.type = .Inactive;
		}
		case .Obsidian; {
			a.flags |= .Static;
			a.max_hp = 1;

			a.body.type = .Static;
			a.body.size = .{16,16};
			a.body.is_a = .Wall;
			a.body.collides_with = .Pawn;

			a.proc_ondeath = (a : *Actor) {
				spawn(.StoneDust, a.position);
				spawn(.Explosion, a.position);
			}
		}

		case .Bush; {
			a.flags |= .Pickupable;
			a.damaged_by = .Explosion | .Normal;
			a.max_hp = 1;
			a.body.type = .Kinematic;
			a.body.size = .{12,12};
			a.body.is_a = .Pawn;
			a.body.collides_with = .Pawn | .Wall;

			a.proc_on_pickup = (a : *Actor) {
				a.body.type = .Dynamic;
			};

			a.proc_ondeath = (a : *Actor) {
				spawn(.ManaGem, a.position);
				spawn(.Explosion, a.position);
			}
		}

		case .ManaGem; {
			a.flags |= .Invulnerable | .Pickupable;
			a.body.type = .Dynamic;
			a.body.size = .{8,8};
			a.body.is_a = .Pawn;
			a.body.collides_with = .Pawn | .Wall;

			a.damage_collider.type = .Trigger;
			a.damage_collider.collides_with = .Hero;
			a.damage_collider.size = Vector2.{16,16};

			a.proc_onoverlap_damage = (a : *Actor, other : *Actor) {
				assert(other.type == .Hero);
				add_mana(other, 1);
				destroy(a);

				sfx := play_sound(.PickupThrow);
				sfx.user_volume_scale = random_get_within_range(0.15, 0.2);
				sfx.rate_scale = random_get_within_range(0.7, 0.8); 
			}
		}

		case .Tile; {
			a.sprite.layer = -100;
			a.flags |= .Invulnerable | .Static;
			a.body.type = .Inactive;
		}

		case .Tile_Magma; {
			a.sprite.layer = -100;
			a.flags |= .Invulnerable | .Static;
			//a.body.type = .Static;
			a.damage = 1.;
			a.damage_type |= .Normal | .Fire;
			a.damage_collider.type = .Trigger;
			a.damage_collider.collides_with = .Pawn;
			a.damage_collider.size = Vector2.{16,16};

			a.proc_onoverlap_damage = (a : *Actor, other : *Actor) {
				damage(other, a.damage, a.damage_type, a.position);
			}
		}

		case .Marker; { }

		case .Pebble; {
			a.max_hp = 1;
			a.damaged_by = .Normal;
			a.body.type = .Dynamic;
			a.body.size = .{8,8};
			a.body.is_a = .Pawn;
			a.body.collides_with = .Pawn | .Wall;
			a.linear_drag = 300;
			a.lifetime = 0.5;
		}
	}

	a.hp = a.max_hp;
	add_mana(a, a.max_mana);

	if a.flags & .Pickupable {
		a.marker = spawn(.Marker);
		attach(a, a.marker, .{0,20});
	}

	if a.proc_begin a.proc_begin(a);

	return a;
}

get_actor_tid :: (type : ActorType) -> TextureID {
	if type== {
		case .Hero; 		return TextureID.Hero;
		case .Bug; 			return TextureID.Bug;
		case .Corpse; 		return TextureID.Corpse;
		case .Bomb;			return TextureID.Bomb;
		case .Stone;		return TextureID.Stone;
		case .StoneDust;	return TextureID.StoneDust;
		case .Obsidian;		return TextureID.Obsidian;
		case .Bush;			return TextureID.Bush;
		case .ManaGem;		return TextureID.ManaGem;
		case .Pebble;		return TextureID.Pebble;
		case .Tile;			return TextureID.Tile_01;
		case .Tile_Magma;	return TextureID.Tile_Magma;
		case .Marker; 		return TextureID.Marker;
	}
	assert(false);
	return .COUNT;
}

get_actor_sprite :: (type : ActorType) -> *Sprite {
	tid := get_actor_tid(type);
	return get_sprite(tid);
}

//@CLEAN
//get_actor_sprite_copy :: (type : ActorType) -> Sprite {
//	sprite := get_actor_sprite(type);
//	result := Sprite.{};
//	memcpy(*result, sprite, size_of(Sprite));
//	for sprite.frames {
//		array_add(*result.frames, it);
//	}
//	return result;
//}

kill :: (actor : *Actor) {
	assert(actor.flags & .Dead == 0);
	actor.flags |= .Dead;
	sprite_reset(*actor.sprite);
	sprite_pause(*actor.sprite);

	spawn(.Generic, actor.position);

	// if held_item, clear it out from our parent, we want to avoid triggering vfx w/ item_drop
	if actor.parent {
		if actor.parent.held_item == actor 
			actor.parent.held_item = null;

		detach(actor);
	}

	if actor.proc_ondeath actor.proc_ondeath(actor);

	destroy(actor);
}

damage :: (actor : *Actor, amount : float, damage_type : DamageType, origin : Vector2, knockback := 15.) {
	assert(amount > 0);
	if actor.damaged_by & damage_type == 0 return;

	if actor.flags & .Invulnerable == 0 {
		actor.hp -= amount;
		actor.sprite.tint_mult = lerp(RED, WHITE, actor.hp/actor.max_hp);
	}

	// knockback
	if actor.flags & .Static == 0 {
		dir := origin - actor.position;
		dir = normalize(dir) * knockback;
		actor.position -= dir;
	}

	sfx := play_sound(.Hit);
	sfx.user_volume_scale = random_get_within_range(0.3, 0.5);
	sfx.rate_scale = random_get_within_range(0.75, 1);

	if actor.hp <= 0 {
		kill(actor);
	}
}

//@CLEAN slow
damage_all_overlapping :: (a : *Actor) {
	for i : actors_head..actors_tail {
		b := *actors[i];
		if a == b continue;

		if !is_in_partition_range(a,b) continue;

		if is_overlap(b.position, *b.body, a.position, *a.damage_collider)
		{
			damage(b, a.damage, a.damage_type, a.position);
		}
	}
}

onhit_damage_by_velocity :: (a0 : *Actor, a1 : *Actor) {
	if a1.type == .Hero return;

	VELOCITY_DMG_THRESHOLD :: 250.*250.;
	v := length_squared(a0.velocity);
	if v > VELOCITY_DMG_THRESHOLD {
		damage(a0, 1, .Normal, a0.position);
		damage(a1, 1, .Normal, a0.position);
	}
};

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
	sfx.user_volume_scale = random_get_within_range(0.15, 0.2);
	sfx.rate_scale = random_get_within_range(0.7, 0.8); 
}

hero_throw_strength := 375.;

item_drop :: (owner : *Actor) {
	assert(owner != null);

	if !is_holding_item(owner) return;

	item := owner.held_item;
	if item.proc_ondropped 
		item.proc_ondropped(item);

	// throw if moving
	//@TODO prob a more clever math to find if we're moving
	if length_squared(owner.position - owner.prev_position) > 0 {
		item.velocity = owner.direction * hero_throw_strength;

		sfx := play_sound(.PickupThrow);
		sfx.user_volume_scale = random_get_within_range(0.15, 0.2);
		sfx.rate_scale = random_get_within_range(0.7, 0.8); 
	}
	else
	{
		sfx := play_sound(.PickupDrop);
		sfx.user_volume_scale = random_get_within_range(0.15, 0.2);
		sfx.rate_scale = random_get_within_range(0.6, 0.7); 
	}

	detach(item);
	item.body.enabled = true;
	owner.held_item = null;
}

/* @TODO staticly declared skills
Skill :: struct {
	type : ActorSkill;
	cost := 0;
	cooldown := 0.;
}

SkillMap :: struct {
	skills : [ActorSkill.COUNT] Skill;

	skills[.BombGlove] = .{
		type = .BombGlove,
		cost = 1,
		cooldown = 0.,
	};

}
*/
//@CLEAN
//skills[.BombGlove] = .{
//	type = .BombGlove,
//	cost = 1,
//	cooldown = 0.,
//};

//@TODO maybe make this a static map?
// defined struct for skills
get_cost :: (skill : ActorSkill) -> s64 {
	if skill == {
		case .BombGlove; return 1;
		case .BombCharge; return 0;
		case .BugGun; return 1;
		case .SlingShot; return 1;
	}
	assert(false, "Skill not found: %", skill);
	return 0;
}

get_cooldown :: (skill : ActorSkill) -> float {
	if skill == {
		case .BombGlove; return 0;
		case .BombCharge; return 7.;
		case .BugGun; return 0;
		case .SlingShot; return 0;
	}
	assert(false, "Skill not found: %", skill);
	return 0;
}

use_skill :: (a : *Actor) {
	if is_holding_item(a) {
		item_drop(a);
		return;
	}

	cost := get_cost(a.skill);
	if a.mana < cost {
		return;
	}

	cooldown := get_cooldown(a.skill);
	if cooldown > 0 && a.skill_cooldown_dt > 0 {
		return;
	}

	// pay
	a.mana -= cost;
	a.skill_cooldown_dt = cooldown;

	if a.skill == {
		case .BombCharge; #through;
		case .BombGlove; {
			bomb := spawn(.Bomb, a.position);
			item_pickup(bomb, a);
		}
		case .BugGun; {
			bug := spawn(.Bug, a.position);
			bug.velocity = a.direction * hero_throw_strength;
		}
		case .SlingShot; {
			Pebble := spawn(.Pebble, a.position);
			Pebble.velocity = a.direction * hero_throw_strength;
		}
	}
}

add_mana :: (a : *Actor, amount : s64) {
	a.mana = clamp(0, a.max_mana, a.mana+amount);
}

#load "engine.jai";
#load "level.jai";
