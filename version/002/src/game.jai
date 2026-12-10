/* Game C prototype - 1 Sep 2025

Idea: bomber man, different bomb elements, time travel adventure (metroid-time-ia)
walls blocked by different stone types

Game Log - 3 Sept 2025
Games I was thinking about
Zelda: Link To The Past, Animal Well, Hollow Knight, Chrono Trigger
Zelda: OOT, Zelda (og NES), Binding of Isaas, Outer Wilds

Game Log - 4 Sept 2025
Throwing stuff is the fun focus

Level Design coming online.
Level 0 - [Year 100 AC, future] Ruins -> find Green Portal (portals always link to 1 crystal)
Level 1 - [Year 100 BC, past] Town, spawn at the Green Crystal around lab, 
	Green Crystal responsible for The Calamity at Year 0.
*/

//@TODO find a way to set this via metaprogramming
level_start :: level_0;

engine_cfg := EngineConfig.{
	name = "Game C",
	width = 640,
	height = 480,
	aspect = 640. / 480.,
	x = 500,
	y = 100,
	bg_color = G_GREY4,
	
	begin_func = game_begin,
	tick_func = game_tick,
	render_pre_func = game_render_pre,
	render_post_func = game_render_post,
	
	asset_folder = "assets",
	img_folder = "/img",
	font = "OpenSans-BoldItalic.ttf",

	fps = -1, //144,
	vsync = false,

	debug_ui_enabled = true,
};

game_paused := false;
game_over := false;

hero : *Actor;
input_up := false;
input_down := false;
input_right := false;
input_left := false;

bgm_0 : Sound_Data;

main :: () {
	print("Game Init\n");
	engine_init(engine_cfg);
	game_teardown();
}

game_begin :: () {
	print("~~ Game Begin ~~\n");
	game_over = false;

	level_begin(*level_start);

	assert(hero != null);
}

game_teardown :: () {
	print("Game Teardown\n");

	actors_to_destroy := actors;
	for actors_to_destroy {
		destroy(it);
	}
	assert(actors.count == 0);

	//@TODO move this to engine.jai
	//stop_stream_abruptly(*bgm_0);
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

	if game_paused  return;
    if game_over  return;

    assert(hero != null);
	input_up = is_input_down(87) || is_input_down(.ARROW_UP); //w
	input_down = is_input_down(83) || is_input_down(.ARROW_DOWN); //s
	input_left = is_input_down(65) || is_input_down(.ARROW_LEFT); //a
	input_right = is_input_down(68) || is_input_down(.ARROW_RIGHT); //d
    
    for a : actors {
    	if (a.proc_tick) {
    		// kind of sloppy that we have to check this but code below might be invalid 
    		if game_over return;

    		a.proc_tick(a, dt);
    	}

    	a.skill_cooldown_dt = max(0., a.skill_cooldown_dt - dt);

		//@TODO we probably need a better entity attachment pattern
    	if a.marker {
    		assert(xx(a.flags & .Pickupable));
			a.marker.position = a.position;
			a.marker.sprite.visible = false;

			//@OPTIMIZE spatial partition 
			//@TODO could generalize this to all actors
			// but keeping to the Hero for speed
			holding := is_holding_item(hero);
			if !holding && is_overlap(a.position, *a.body, hero.position, *hero.interact_collider){
				a.marker.sprite.visible = true;
			}
		}

		//@TODO needs fixing
		// actor trigger checks
		/*
		for b : actors {
			assert(b != null);
			if a == null break; // a may have been destroyed
			if b.proc_onoverlap_damage == null continue;
			if a.id == b.id continue;

			if !is_in_partition_range(a.entity, b.entity) continue;

			if is_overlap(a.position, *a.body, b.position, *b.damage_collider){
				b.proc_onoverlap_damage(b, a); //@TODO confusing interface of who is who
			}
		}
		*/
    }

    destroy_pending_actors();
}

toggle_pause :: () {
	game_paused = !game_paused;
	pause_physics = game_paused;
	play_sound(.Pause);
}

game_render_pre :: () {
	for actors if (it.proc_render_pre) it.proc_render_pre(it, dt);
}

draw_text :: (line : s64, format_string: string, args: .. Any) {
	text := tprint(format_string, ..args);
	text_width := prepare_text(hud_font, text);
    text_y := window_height - hud_font.character_height * line;
    draw_prepared_text(hud_font, 0, text_y, G_WHITE);
}

game_render_post :: () {
	for actors if (it.proc_render_post) { it.proc_render_post(it, dt); }

	draw_text(1, "HP: % / %", hero.hp, hero.max_hp);
	draw_text(2, "Mana: % / %", hero.mana, hero.max_mana);
	draw_text(3, "[Q] Skill: % / CD=%", hero.skill, formatFloat(hero.skill_cooldown_dt, trailing_width=2));
	draw_text(4, "[E] Pickup");

	draw_text(6, "[Arrows/WASD] Move");

	draw_text(8, "[TAB] Pause");
	draw_text(9, "[ENTER] Restart");
	draw_text(10, "[F2] Mute");


	if game_paused {
		text := "PAUSED";
		text_width := prepare_text(hud_font, text);
		text_x := (window_width - text_width) / 2;
	    text_y := window_height * 0.8;
	    draw_prepared_text(hud_font, text_x, xx text_y, G_WHITE);
	}

	if game_over {
		text := "You are DEAD - [ENTER] respawn";
		text_width := prepare_text(hud_font, text);
		text_x := (window_width - text_width) / 2;
	    text_y := window_height * 0.8;
	    draw_prepared_text(hud_font, text_x, xx text_y, G_RED3);
	}

	if debug_draw_pallette {
		draw_pallet();
	}

	if debug_colliders {
		for actors {
			draw_collider(it.position, *it.interact_collider);
			draw_collider(it.position, *it.damage_collider);
		}
	}
}

// actor.jai - Managed game actors
// Actor - an entity with game specific data wrapped around it
Actor :: struct {
	using entity : *Entity;
	type : ActorType;
	flags : ActorFlags;

	proc_begin : ActorBeginFunc;
	proc_tick : ActorTickFunc;
	proc_ondropped : ActorActivateFunc;
	proc_on_pickup : ActorActivateFunc;
	proc_ondeath : ActorActivateFunc;
	proc_render_pre : ActorRenderFunc;
	proc_render_post : ActorRenderFunc;
	//proc_on_overlap_begin : ActorProc_ColliderOverlapBegin;

	speed := Vector2.{1,1};
	hp := 0.;
	max_hp := 1.;
	damage := 0.;
	damage_type := DamageType.Normal;
	damaged_by : DamageType;
	damage_collider : Collider;
	proc_onoverlap_damage : (a:*Actor, other : *Actor);
	//damage_invicibility_dt //@TODO iframes?

	lifetime := -1.;
	lifetime_dt := 0.;

	held_item : *Actor;
	interact_collider : Collider;
	marker : *Entity; //@TODO not sure about this, we just want to display a sprite

	children : [..]*Actor;
	parent : *Actor;
	relative_position : Vector2;

	mana := 0;
	max_mana := 3;
	skill : ActorSkill;
	skill_cooldown_dt := 0.;
	//owned_skills : ActorSkill; //@TODO inventory
}

ActorType :: enum_flags s64 {
	Hero 		:: 1;
	Bug 		:: 1<<1;
	Corpse 		:: 1<<2;
	Bomb 		:: 1<<3;
	Stone 		:: 1<<4;
	StoneDust 	:: 1<<5;
	Obsidian 	:: 1<<6;
	Bush 		:: 1<<7;
	ManaGem		:: 1<<8;

	Tile 		:: 1<<20;
	Tile_Magma 	:: 1<<21;
}

ActorFlags :: enum_flags u8 {
	PendingDestroy 	:: 1<<1;

	Dead 			:: 1<<2;
	Static 			:: 1<<3;
	Invulnerable	:: 1<<4;
	CanPickup		:: 1<<5;
	Pickupable		:: 1<<6;
}

DamageType :: enum_flags u32 {
	Normal 		:: 1;
	Explosion 	:: 1<<1;
	Fire 		:: 1<<2;
}

ActorSkill :: enum_flags u32 {
	BombGlove;
	BombCharge;
	//SlingShot; //@TODO
}

ActorBeginFunc :: #type (actor : *Actor);
ActorTickFunc :: #type (actor : *Actor, dt : float);
ActorActivateFunc :: #type (actor : *Actor);
ActorRenderFunc :: #type (actor : *Actor, dt : float);
ActorProc_ColliderOverlapBegin :: #type (a0 : *Actor, a1 : *Actor);

actors : [..] *Actor;

spawn :: (actor_type : ActorType, pos := Vector2.{0,0}) -> *Actor{
	a := New(Actor);
	a.type = actor_type;
	a.entity = init_entity();
	
	if actor_type == {
		case .Hero; {
			//@TODO define sprite data in a SpriteAsset
			a.entity.sprite = init_sprite(.Hero); 
			a.speed.x = 50;
			a.speed.y = 50;
			a.max_hp = 3;
			a.damage = 0;
			a.damaged_by = .Normal;

			a.body.type = .Dynamic;
			a.body.size = .{12,12};
			a.body.is_a = .Pawn;
			a.body.collides_with = .Wall | .Pawn;

			a.interact_collider.type = .Trigger;
			a.interact_collider.size = .{22,22};
			a.interact_collider.is_a = .Pawn;
			a.interact_collider.collides_with = .Pawn;

			a.skill = .BombGlove;

			a.proc_tick = (a : *Actor, dt : float) {
				assert(a.type & .Hero != 0);
				proc_tick_default(a);

				// movement
				dv : Vector2;
			    if input_up  dv.y += 1.;
			    if input_down dv.y -= 1.;
			    if input_right dv.x += 1.;
			    if input_left dv.x -= 1.;

				a.position.x += dv.x * a.speed.x * dt;
				a.position.y += dv.y * a.speed.y * dt;

				// cam lerp 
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
			    		for b : actors {
				    		if b.id == -1 continue;
				    		if a.id == b.id continue;
				    		if b.flags & .Pickupable == 0 continue;

				    		if !is_in_partition_range(a.entity, b.entity) continue;

				    		if is_overlap(a.position, *a.interact_collider, b.position, *b.body) {
				    			//@TODO update to a generic interact(target, owner); allow consumables
				    			item_pickup(b, a);

				    			// pickup our first one
				    			//@TODO refine this to base on direction
				    			break;
				    		}
				    	}
			    	}
		    	}

		    	// skills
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
			}

			a.proc_ondeath = (a : *Actor) {
				game_over = true;
				spawn(.Corpse, a.position);
				destroy(a);
			}
		}
		
		case .Bug; {
			a.entity.sprite = init_sprite(.Bug, frames=4, play_length=0.25);

			a.flags |= .Pickupable;
			a.max_hp = 1;
			a.damaged_by = .Normal;
			a.speed = Vector2.{10,10};

			a.body.type = .Dynamic;
			a.body.size = .{8,8};
			a.body.is_a = .Pawn;
			a.body.collides_with = .Pawn | .Wall;

			a.proc_tick = (a : *Actor, dt : float) {
				assert(a.type & .Bug != 0);
				proc_tick_default(a);
			}

			a.proc_ondeath = (a : *Actor) {
				pos := a.position;
				pos.x = random_get_within_range(pos.x -10, pos.x + 10);
				pos.y = random_get_within_range(pos.y -10, pos.y + 10);
				spawn(.ManaGem, pos);
				spawn(.Corpse, a.position);
				destroy(a);
			}
		}

		case .Corpse; {
			a.entity.sprite = init_sprite(.Corpse);
			a.flags |= .Invulnerable | .Pickupable;
			a.body.type = .Dynamic;
			a.body.size = .{8,8};
			a.body.is_a = .Pawn;
			a.body.collides_with = .Pawn | .Wall;
		}

		case .Bomb; {
			a.entity.sprite = init_sprite(.Bomb);
			a.flags |= .Pickupable;
			a.damage = 1;
			a.damage_type |= .Explosion;
			a.damage_collider.type = .Trigger;
			a.damage_collider.size = .{50,50};
			a.damage_collider.collides_with = .Pawn | .Wall;

			a.body.type = .Dynamic;
			a.body.size = .{16,16};
			a.body.is_a = .Pawn;
			a.body.collides_with = .Pawn | .Wall;

			a.proc_ondropped = (a : *Actor) {
				a.lifetime = 3;
				a.lifetime_dt = 0.;
			}

			a.proc_tick = (a : *Actor, dt : float) {
				proc_tick_default(a);

				if a.lifetime < 0 return;

				//explode
				a.lifetime_dt += dt;
				a.sprite.tint = lerp(G_WHITE, G_RED, a.lifetime_dt/a.lifetime);
				if a.lifetime_dt >= a.lifetime {
					damage_all_overlapping(a);
					spawn(.Explosion, a.position);
					destroy(a);

					sfx := play_sound(.Death);
					sfx.user_volume_scale = random_get_within_range(0.3, 0.5);
					sfx.rate_scale = random_get_within_range(0.75, 1);
				}
			}
		}

		case .Stone; {
			a.entity.sprite = init_sprite(.Stone);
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
				destroy(a);
			}
		}
		case .StoneDust; {
			a.entity.sprite = init_sprite(.StoneDust);
			a.flags |= .Invulnerable;
			a.sprite.layer = -5;
			a.body.type = .Inactive;
		}
		case .Obsidian; {
			a.entity.sprite = init_sprite(.Obsidian);
			a.flags |= .Static;
			a.max_hp = 1;

			a.body.type = .Static;
			a.body.size = .{16,16};
			a.body.is_a = .Wall;
			a.body.collides_with = .Pawn;

			a.proc_ondeath = (a : *Actor) {
				spawn(.StoneDust, a.position);
				spawn(.Explosion, a.position);
				destroy(a);
			}
		}

		case .Bush; {
			a.entity.sprite = init_sprite(.Bush);
			a.flags |= .Pickupable;
			a.damaged_by = .Explosion | .Normal;
			a.max_hp = 1;
			a.body.type = .Kinematic;
			a.body.size = .{8,8};
			a.body.is_a = .Pawn;
			a.body.collides_with = .Pawn | .Wall;

			a.proc_ondeath = (a : *Actor) {
				spawn(.ManaGem, a.position);
				spawn(.Explosion, a.position);
				destroy(a);
			}
		}

		case .ManaGem; {
			a.entity.sprite = init_sprite(.ManaGem, frames=4, play_length=.25);
			a.flags |= .Invulnerable | .Pickupable;
			a.body.type = .Dynamic;
			a.body.size = .{8,8};
			a.body.is_a = .Pawn;
			a.body.collides_with = .Pawn | .Wall;

			a.proc_on_pickup = (a :*Actor) {
				add_mana(a.parent, 1);

				//@TODO kind of weird and out of the way
				// can probably destroy off collider in some way
				item_drop(a.parent);
				destroy(a);
			}
		}


		case .Tile; {
			a.entity.sprite = init_sprite(.Tile_01);
			a.sprite.layer = -100;
			a.flags |= .Invulnerable | .Static;
			a.body.type = .Inactive;
		}

		case .Tile_Magma; {
			a.entity.sprite = init_sprite(.Tile_Magma, frames=4, play_length=1);
			a.sprite.layer = -100;
			a.flags |= .Invulnerable | .Static;
			a.body.type = .Static;
			a.damage = 1.;
			a.damage_type |= .Normal | .Fire;
			a.damage_collider.type = .Trigger;
			a.damage_collider.collides_with = .Pawn;
			a.damage_collider.size = Vector2.{8,8};

			//@OPTIMIZE very expensive in current implementation
			a.proc_tick = (a : *Actor, dt : float) {
				damage_all_overlapping(a);
			};
			//a.proc_onoverlap_damage = (a : *Actor, other : *Actor) {
			//	damage(other, a.damage, a.damage_type, a.position);
			//}
		}
	}

	a.entity.position = pos;
	a.hp = a.max_hp;
	add_mana(a, a.max_mana);

	if a.flags & .Pickupable {
		a.marker = init_entity();
		a.marker.sprite = init_sprite(.Marker, frames=3, play_length=0.5);
		a.marker.sprite.layer = 200;
		a.marker.sprite.offset = .{0,20};
	}

	array_add(*actors, a);

	if a.proc_begin a.proc_begin(a);

	return a;
}

//@TODO not sure yet how this should be folded into ticking all actors by default.
proc_tick_default :: (actor : *Actor) {
	for actor.children {
		it.position = actor.position;
		it.position += it.relative_position;
	}
}

destroy :: (actor : *Actor) {
	actor.flags |= .PendingDestroy;
}

destroy_finalize :: (actor : *Actor) {
	array_unordered_remove_by_value(*actors, actor);
	deinit_entity(actor.entity);

	if actor.marker {
		deinit_entity(actor.marker);
		actor.marker = null;
	}

    free(actor);
}

destroy_pending_actors :: () {
	actors_to_destroy : [..] *Actor;
	for actors {
		if it.flags & .PendingDestroy
			array_add(*actors_to_destroy, it);
	}
	for actors_to_destroy {
		destroy_finalize(it);
	}
	array_reset(*actors_to_destroy);
}

respawn :: (actor : *Actor) {
	actor.flags &= ~.Dead;
	actor.hp = actor.max_hp;
	actor.sprite.tint = WHITE;
	sprite_play(*actor.sprite);
}

kill :: (actor : *Actor) {
	if actor.flags & .Dead return;

	actor.flags |= .Dead;
	sprite_reset(*actor.sprite);
	sprite_pause(*actor.sprite);

	spawn(.Generic, actor.position);
	
	if actor.proc_ondeath actor.proc_ondeath(actor);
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
	for actors {
		if a.id == it.id continue;

		if !is_in_partition_range(a.entity, it.entity) continue;

		if is_overlap(it.position, *it.body, a.position, *a.damage_collider)
		{
			damage(it, a.damage, a.damage_type, a.position);
		}
	}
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
		print("dir %\n", owner.direction);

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

//@TODO maybe make this a static map?
get_cost :: (skill : ActorSkill) -> s64 {
	if skill == {
		case .BombGlove; return 1;
		case .BombCharge; return 0;
	}
	assert(false, "Skill not found: %", skill);
	return 0;
}

get_cooldown :: (skill : ActorSkill) -> float {
	if skill == {
		case .BombGlove; return 0;
		case .BombCharge; return 7.;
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
	}
}

add_mana :: (a : *Actor, amount : s64) {
	a.mana = clamp(0, a.max_mana, a.mana+amount);
}

#load "engine.jai";
#load "level.jai";
