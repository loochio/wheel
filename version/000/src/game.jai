// Game A prototype - 24 Aug 2025
//
// The idea was to be an incremental game, where you try to keep your chickens alive.
// The chickens poop gold every day.
// If the chickens get too unhappy, they die.

engine_cfg := EngineConfig.{
	name = "Game A",
	width = 640,
	height = 480,
	aspect = 640. / 480.,
	x = 400,
	y = 200,
	bg_color = COLOR_DARK,
	begin_func = game_begin,
	tick_func = game_tick,
	render_func = game_render,
	asset_folder = "assets",
	img_folder = "/img",

	//fps = -1, //144,
	//vsync = false,
};

game_paused := false;

GRID_SIZE :: 12;

MonGrid :: struct {
	cells : [GRID_SIZE][GRID_SIZE] MonCell;
	CELL_SIZE :: 32.0;
	pos :: Vector2.{0,0};
}

MonCell :: struct {
	using entity : *Entity;
	grid_x : s64;
	grid_y : s64;
	occupant : *Entity;
}

grid : MonGrid;
happiness : [MAX_ENTITY_COUNT] float;
age : [MAX_ENTITY_COUNT] s64; 

// cursor configs
Cursor :: struct {
	using entity : *Entity;
	radius := 25.0;
	thickness : float = 2;
	inner_radius : float = 0;
	color := COLOR_LIGHT;
	color_inner := COLOR_LIGHT;
	speed := 0.01;
}
cursor : Cursor;

cell_radius := 15.0;

// Game session stats, should be reset at game_begin()
round_complete := false;
day_count := 0;
alive_count := 0;
time_to_sim :: 4.0;
time_to_pet : float = 3;
dt_to_pet : float = 0;
dt_to_sim : float = 0;
HAPPINESS_START := 1.0;
BREED_CHANCE := 0.2;
HAPPY_LONELY := -0.3;
HAPPY_ANXIETY := -0.3;
HAPPY_PET := 0.5;
happy_daily_min := -0.1;
happy_daily_max := -0.1;
happiness_base_max := 0.95;
age_coefficient := 1.2;
inventory_gold := 0;
gold_grant_base := 1;

// sfx
sfx_heal : Sound_Data;

main :: () {
	print("Game Init\n");

	debug_camera_rendering = false;
	debug_mouse_position = false;

	engine_init(engine_cfg);
	game_teardown();
}

game_begin :: () {
	print("Game Begin\n");
	round_complete = false;
	alive_count = 0;
	day_count = 0;
	inventory_gold = 0;
	dt_to_pet = 0;
	dt_to_sim = 0;

	sfx_heal = load_sound("shield_begin.wav");
	//sfx_heal = load_sound("click.mp3");
	//sfx_heal = load_sound("click.wav");

	// grid defaults
	for i: 0..GRID_SIZE-1 {
		for j: 0..GRID_SIZE-1 {
			grid.cells[i][j].grid_x = i;
			grid.cells[i][j].grid_y = j;
			grid.cells[i][j].entity = spawn(.Cell, 
				Vector2.{grid.pos.x + grid.CELL_SIZE*i, grid.pos.y + grid.CELL_SIZE*j});
		}
	}

	cursor.entity = spawn(.Cursor);

	spawn(.Chicken, 2, 9);
	spawn(.Chicken, 3, 9);
	spawn(.Chicken, 4, 9);
	spawn(.Chicken, 4, 10);
	spawn(.Chicken, 3, 11);

	spawn(.Chicken, 8, 4);
	spawn(.Chicken, 9, 4);
	spawn(.Chicken, 10, 4);
	spawn(.Chicken, 10, 5);
	spawn(.Chicken, 9, 6);

	//toggle_mute(); //default
	camera_reset();
}

game_teardown :: () {
	print("Game Teardown\n");
	for i: 0..GRID_SIZE-1 {
		for j: 0..GRID_SIZE-1 {
			grid.cells[i][j].occupant = null;
			grid.cells[i][j].entity = null;
		}
	}

	clear_entities();
}

game_restart :: () {
	print("Game Restart\n");
	game_teardown();
	game_begin();
}

camera_reset :: () {
	camera.position.x = grid.pos.x + grid.CELL_SIZE * GRID_SIZE/2;
	camera.position.y = grid.pos.y + grid.CELL_SIZE * GRID_SIZE/2;
	camera.zoom = 1.;
}

game_tick :: (dt : float) -> bool {
	for event : events_this_frame {
        if event.type == .QUIT || (event.key_code == .ESCAPE && event.key_pressed){
    		print("Game - EXIT\n");
            return true;
        }

        if event.key_code == .TAB && event.key_pressed {
        	toggle_pause();
        }
        if event.key_code == .F1 && event.key_pressed {
        	toggle_mute();
        }
        if event.key_code == .F2 && event.key_pressed {
        	game_restart();
        }
        if event.key_code == .F3 && event.key_pressed {
        	camera_reset();
        }

        // temp cam controls
        if event.key_code == .ARROW_UP && event.key_pressed {
        	camera.position.y += 5;
        }
        if event.key_code == .ARROW_DOWN && event.key_pressed {
        	camera.position.y -= 5;
        }
        if event.key_code == .ARROW_RIGHT && event.key_pressed {
        	camera.position.x += 5;
        }
        if event.key_code == .ARROW_LEFT && event.key_pressed {
        	camera.position.x -= 5;
        }
        if event.key_code == .PAGE_UP && event.key_pressed {
        	camera.zoom += 0.1;
        }
        if event.key_code == .PAGE_DOWN && event.key_pressed {
        	camera.zoom -= 0.1;
        }
    }

    if game_paused {
    	return false;
    }

    if round_complete {
    	//@TODO go to shop
    	return false;
    }

    // cursor updates
	dt_to_pet += dt;
	if dt_to_pet > time_to_pet {
		
		dt_to_pet = 0;

		// petting, cursor check
		for i: 0..GRID_SIZE-1 {
			for j: 0..GRID_SIZE-1 {
				cell := *grid.cells[i][j];

				if cell.occupant == null continue;

				f : EntityFlags = cast(EntityFlags)cell.occupant.flags;
				hit := is_circle_overlap(cell.occupant.position, cell_radius, cursor.position, cursor.radius);
				if hit && f & EntityFlags.PETTABLE {
					update_happy(cell.occupant, HAPPY_PET, i, j);
				}
			}
		}
	}
	pet_progress := dt_to_pet / time_to_pet;
	cursor.inner_radius = lerp(0, cursor.radius, pet_progress);
	cursor.position.x = lerp(cursor.position.x, mouse_pos_world.x, cursor.speed);
	cursor.position.y = lerp(cursor.position.y, mouse_pos_world.y, cursor.speed);

	// simulation updates
	dt_to_sim += dt;
	if dt_to_sim > time_to_sim {
		print("Ending Day % | Gold=% | Alive=%\n", day_count, inventory_gold, alive_count);

		day_count += 1;
		dt_to_sim = 0;

		cells_to_breed : [..] *MonCell;
		cells_to_lonely : [..] *MonCell;
		cells_to_anxiety : [..] *MonCell;

		// neighbor counts
		for i: 0..GRID_SIZE-1 {
			for j: 0..GRID_SIZE-1 {
				cell := *grid.cells[i][j];
				neighbors := 0;

				if is_cell_occupied(i-1, j-1)	neighbors += 1;
				if is_cell_occupied(i-1, j)		neighbors += 1;
				if is_cell_occupied(i-1, j+1)	neighbors += 1;
				if is_cell_occupied(i, j-1)		neighbors += 1;
				if is_cell_occupied(i, j+1)		neighbors += 1;
				if is_cell_occupied(i+1, j-1)	neighbors += 1;
				if is_cell_occupied(i+1, j)		neighbors += 1;
				if is_cell_occupied(i+1, j+1)	neighbors += 1;

				if cell.occupant == null && neighbors == 3 {
					if random_get_within_range(0, 1) < BREED_CHANCE {
						array_add(*cells_to_breed, cell);
					}
				}
				if cell.occupant != null {
					if neighbors < 2 {
						array_add(*cells_to_lonely, cell);
					}
					else if neighbors >= 4 {
						array_add(*cells_to_anxiety, cell);
					}
				}
			}
		}

		// occupant updates, inventory, age
		for i: 0..GRID_SIZE-1 {
			for j: 0..GRID_SIZE-1 {
				cell := *grid.cells[i][j];

				if cell.occupant == null continue;

				if cell.occupant.flags & cast(u32)EntityFlags.PETTABLE {
					inventory_gold += gold_grant_base * get_age(cell.occupant);
				}
				age[cell.occupant.id] += 1;

				update_happy(cell.occupant, random_get_within_range(happy_daily_min, happy_daily_max), i, j);
			}
		}

		// breed
		for cells_to_breed {
			spawn(.Chicken, it.grid_x, it.grid_y);
		}

		// Death, lonliness, anxiety
		for cells_to_lonely {
			if it.occupant == null continue;

			update_happy(it.occupant, HAPPY_LONELY, it.grid_x, it.grid_y);
		}

		for cells_to_anxiety {
			if it.occupant == null continue;

			update_happy(it.occupant, HAPPY_ANXIETY, it.grid_x, it.grid_y);
		}

		print("Starting Day % | Gold=% | Alive=%\n", day_count, inventory_gold, alive_count);
	}

    return false;
}

game_render :: () {

	// inner circle
	{
		c := cursor.color_inner;
		c.w = 0.2;
		pos := coords_world_to_window(cursor.position);
		draw_circle(pos, radius_outer=cursor.inner_radius, color=c);
	}

	// outer circle
	{
		c := cursor.color;
		c.w = 0.4;
		pos := coords_world_to_window(cursor.position);
		draw_circle(pos, 
			radius_outer=cursor.radius, radius_inner=cursor.radius-cursor.thickness, 
			color=c);
	}

	// hud
	{
		text := tprint("Day %", day_count);;
		text_width := prepare_text(hud_font, text);
	    text_y := window_height - hud_font.character_height;
	    draw_prepared_text(hud_font, 0, text_y, COLOR_LIGHT);
	}
	{
		text := tprint("Gold: %", inventory_gold);
		text_width := prepare_text(hud_font, text);
	    text_y := window_height - hud_font.character_height*2;
	    draw_prepared_text(hud_font, 0, text_y, COLOR_LIGHT);
	}
	{
		text := tprint("FPS: %", formatFloat(fps, trailing_width=2));
		text_width := prepare_text(hud_font, text);
	    text_y := window_height - hud_font.character_height*3;
	    draw_prepared_text(hud_font, 0, text_y, COLOR_LIGHT);
	}

	{	
		text_width := prepare_text(hud_font, "F3 - reset cam");
	    text_y := hud_font.character_height*5;
	    draw_prepared_text(hud_font, 0, text_y, COLOR_LIGHT);
	}
	{	
		text_width := prepare_text(hud_font, "Arrows - pan camera");
	    text_y := hud_font.character_height*4;
	    draw_prepared_text(hud_font, 0, text_y, COLOR_LIGHT);
	}
	{
		text_width := prepare_text(hud_font, "Page Up/Down - Zoom");
	    text_y := hud_font.character_height*3;
	    draw_prepared_text(hud_font, 0, text_y, COLOR_LIGHT);
	}
	{
		text_width := prepare_text(hud_font, "TAB - Pause");
	    text_y := hud_font.character_height*2;
	    draw_prepared_text(hud_font, 0, text_y, COLOR_LIGHT);
	}
	{
		text_width := prepare_text(hud_font, "F1 - Mute");
	    text_y := hud_font.character_height;
	    draw_prepared_text(hud_font, 0, text_y, COLOR_LIGHT);
	}
	{
		text_width := prepare_text(hud_font, "F2 - Restart");
	    text_y := 0;
	    draw_prepared_text(hud_font, 0, text_y, COLOR_LIGHT);
	}

	if round_complete {
		text := "Round Complete";
		text_width := prepare_text(hud_font, text);
		text_x := (window_width - text_width) / 2;
	    text_y := window_height/2 + hud_font.character_height*2;
	    draw_prepared_text(hud_font, text_x, text_y, COLOR_LIGHT);
	}

	if game_paused {
		text := "PAUSED";
		text_width := prepare_text(hud_font, text);
		text_x := (window_width - text_width) / 2;
	    text_y := window_height/2;
	    draw_prepared_text(hud_font, text_x, text_y, COLOR_LIGHT);
	}
}

toggle_pause :: () {
	if game_paused {
		print("~~~ Game RESUMED ~~~\n");
		game_paused = false;
	}
	else {
		print("~~~ Game PAUSED ~~~\n");
		game_paused = true;
	}
}


spawn :: (entity_type : EntityType, row : s64, col : s64) {
	entity := spawn(entity_type);
	grid_set_entity(row, col, entity);
	happiness[entity.id] = HAPPINESS_START;
	age[entity.id] = 0;
	update_happy(entity, 0, row, col);
	alive_count += 1;

	// vfx
	emitter := spawn(.Generic, entity.position);
}

kill :: (entity : *Entity) {
	entity.flags &= ~cast(u32)EntityFlags.PETTABLE;
	entity.flags |= cast(u32)EntityFlags.DEAD;
	entity.sprite.visible = false;
	alive_count -= 1;

	// vfx
	emitter := spawn(.Death, entity.position);

	if alive_count <= 0 {
		print("Round COMPLETE\n");
		round_complete = true;
	}
}

grid_set_entity :: (row : s64, col : s64, entity : *Entity) {
	grid.cells[row][col].occupant = entity;
	entity.position = get_cell_pos(row, col);
}

grid_clear_occupant :: (row : s64, col : s64) {
	grid.cells[row][col].occupant = null;
}

get_cell_pos :: (row : s64, col : s64) -> Vector2 {
	return grid.cells[row][col].position;
}

is_cell_occupied :: (row : s64, col : s64) -> bool{
	if row < 0 || col < 0 || row >= GRID_SIZE || col >= GRID_SIZE
		return false;

	return grid.cells[row][col].occupant != null;
}

update_happy :: (e : *Entity, happy_delta : float, row : s64, col : s64) -> float {
	h := happiness[e.id];
	max_happy := pow(happiness_base_max, cast(float)get_age(e));
	happiness[e.id] = clamp(happy_delta+h, 0, max_happy);

	// vfx, sfx
	if happy_delta > 0 {
		spawn(.Heal, e.position);
		sfx := play_sound(*sfx_heal);
		sfx.user_volume_scale = random_get_within_range(0.5, 0.7);
		sfx.rate_scale = random_get_within_range(0.5, 1);
	}

	e.sprite.tint = lerp(COLOR_LIGHT4, COLOR_LIGHT, happiness[e.id]);
	e.sprite.play_rate = lerp(3.0, 0.25, happiness[e.id]);

	if happiness[e.id] <= 0 {
		kill(e);
		grid_clear_occupant(row, col);
	}
	return happiness[e.id];
}

get_age_factor :: (e : *Entity) -> float {
	return pow(cast(float)age[e.id], age_coefficient); 
}

get_age :: (e : *Entity) -> s64 {
	return age[e.id];
}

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

WHITE 		:: Vector4.{1,1,1,1};

//GREY 		:: Vector4.{ 0.780, 0.863, 0.816, 1};
//BLUE 		:: Vector4.{ 0.051, 0.169, 0.271, 1};
//BLUE2 		:: Vector4.{ 0.561, 0.973, 0.886, 1 };
//PURPLE 		:: Vector4.{ 0.565, 0.369, 0.663, 1 };
//PURPLE_DARK	:: Vector4.{ 0.329, 0.306, 0.408, 1 };
//RED 		:: Vector4.{ 0.702, 0.22, 0.192, 1 };
//RED2 		:: Vector4.{ 0.941, 0.310, 0.471, 1 };
//ORANGE 		:: Vector4.{ 0.984, 0.42, 0.114, 1 };
//ORANGE_DARK :: Vector4.{ 0.196, 0.084, 0.022, 1 };
//YELLOW 		:: Vector4.{ 0.976, 0.761, 0.169, 1 };
//GREEN 		:: Vector4.{ 0.835, 0.878, 0.294, 1 };
//GREEN2 		:: Vector4.{ 0.118, 0.737, 0.451, 1 };
//GREEN_DARK 	:: Vector4.{ 0.192, 0.212, 0.220, 1 };


#load "engine.jai";
#load "entity_defs.jai";
