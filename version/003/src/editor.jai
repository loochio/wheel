// editor.jai 
// Date: 7 Sept 2025

editor_level : Level;

EditorTool :: enum u8 {
	PlaceSpawner;
	EraseSpawner;
}

tool := EditorTool.PlaceSpawner;
actor_to_spawn : ActorType;

GRID_SIZE :: 32.;
cursor_size := 1;
cursor_snap_to_grid := true;
cursor_in_deadzone := false;
cursor_position : Vector2;
prev_placement : Vector2;
dirty := false;
deadzone : Vector2;

editor_init :: () {
	print("Editor init");

	register_cmd("save", (args: .. Any) { editor_save(); });
	register_cmd("load", (args: .. Any) { 
		if args.count == 1 {
			arg := args[0];
			path := tprint("%", arg);
			editor_load(path); 
		}
	});
	register_cmd("new", (args: .. Any) { 
		if args.count == 1 {
			arg := args[0];
			name := tprint("%", arg);
			editor_new_level(name); 
		}
	});
	register_cmd("reload", (args: .. Any) { editor_reload(); }); 
	register_cmd("edit_clear", (args: .. Any) { editor_erase();	} );
}

editor_begin :: (level_name : string) {
	print("editor BEGIN: level=%\n", level_name);
	editor_level = .{};
	editor_load(level_name);
}

editor_deinit :: () {
	print("editor deinit: level=%\n", editor_level.name);
}


editor_tick :: (dt : float) {
	deadzone.x = window_width*0.15;
	deadzone.y = xx window_height;
	cursor_in_deadzone = is_cursor_deadzone(mouse_pos_window);

	if !cursor_in_deadzone {
		if cursor_snap_to_grid {
			gx := cast(s64)(mouse_pos_world.x / GRID_SIZE);
			gx2 : float = ifx mouse_pos_world.x >= 0 then gx + 0.5 else gx - 0.5;
			cursor_position.x = gx2 * GRID_SIZE;

			gy := cast(s64)(mouse_pos_world.y / GRID_SIZE);
			gy2 : float = ifx mouse_pos_world.y >= 0 then gy + 0.5 else gy - 0.5;
			cursor_position.y = gy2 * GRID_SIZE;
		}
		else
		{
			cursor_position.x = mouse_pos_world.x;
			cursor_position.y = mouse_pos_world.y;
		}

		// tools
		if is_input_pressed(.MOUSE_BUTTON_LEFT) 
			|| (is_input_down(.MOUSE_BUTTON_LEFT) && is_input_down(.SHIFT)){
			if tool== {
				case .PlaceSpawner; {
					if prev_placement != cursor_position {
						prev_placement = cursor_position;
						spawner := ActorSpawner.{actor_to_spawn, cursor_position};
						array_add(*editor_level.spawners, spawner);
						dirty = true;
					}
				}
				case .EraseSpawner; {
					// find last actor around cursor, delete
					//@TODO this will miss if our actor isn't snapped to grid
					for i: 0..editor_level.spawners.count-1 {
						sp := *editor_level.spawners[i];
						if is_in_circle(cursor_position, sp.position, GRID_SIZE) {
							array_unordered_remove_by_index(*editor_level.spawners, i);
							dirty = true;
							break;
						}
					}
				}
			}
		}
		else if is_input_released(.MOUSE_BUTTON_LEFT) {
			prev_placement = .{99999,99999}; //random big number that we'll never collide with
		}
	}

	// tool selects
	if is_input_pressed(49) { //1
		tool = .PlaceSpawner;
	}
	else if is_input_pressed(50) { //2
		tool = .EraseSpawner;
	}

	EDITOR_CAM_SPEED :: 5.;
	if is_input_down(.ARROW_UP) 		camera.position.y += EDITOR_CAM_SPEED;
	if is_input_down(.ARROW_DOWN) 		camera.position.y -= EDITOR_CAM_SPEED;
	if is_input_down(.ARROW_RIGHT) 		camera.position.x += EDITOR_CAM_SPEED; 
	if is_input_down(.ARROW_LEFT) 		camera.position.x -= EDITOR_CAM_SPEED;

	// actor type
	if is_input_pressed(.PAGE_UP) {
		low, high := enum_range(ActorType);
		actor_to_spawn = ifx actor_to_spawn == xx high then xx low else actor_to_spawn+1;
	}
	if is_input_pressed(.PAGE_DOWN) {
		low, high := enum_range(ActorType);
		actor_to_spawn = ifx actor_to_spawn == xx low then xx high else actor_to_spawn-1;
	}

	// save
	if is_input_pressed(83 /*s*/) && is_input_down(.CTRL) {
		editor_save();
	}
}

editor_render :: () {
	origin := coords_world_to_window(.{0,0});
	draw_circle(origin, 5, color=GREEN);

	//grid
	size := scalar_world_to_window(GRID_SIZE);
	g :: 20;
	for i: -g*2..g*2 {
		for j: -g..g {
			draw_box(.{origin.x+ size*i+size/2, origin.y + size*j+size/2, size, size}, G_BLACK);
		}
	}

	// draw spawners
	for editor_level.spawners {
		sprite := get_actor_sprite(it.type);
		render_sprite(sprite, it.position);

		// draw spawner collider
		//p := coords_world_to_window(it.position);
		//r := GRID_SIZE;
		//draw_circle(p, r, r-2, color=CYAN);
	}

	//cursor
	cp := coords_world_to_window(cursor_position);
	draw_box(.{cp.x, cp.y, size, size}, ifx cursor_in_deadzone then BLACK else YELLOW, 8);

	//deadzone
	draw_square(.{deadzone.x/2, deadzone.y/2}, .{deadzone.x, deadzone.y}, G_PURPLE);

	draw_text :: (line : s64, format_string: string, args: .. Any) {
		text := tprint(format_string, ..args);
		text_width := prepare_text(hud_font, text);
	    text_y := window_height - hud_font.character_height * line;
	    draw_prepared_text(hud_font, 0, text_y, G_WHITE);
	}
	draw_text(1, "Level: % %", editor_level.name, ifx dirty then "[DIRTY]" else "");
	draw_text(2, "Tool=%", tool);
	draw_text(3, "ActorType=%", actor_to_spawn);
	draw_text(4, "Spawners=%", editor_level.spawners.count);
	draw_text(5, "Cursor=%", cursor_position);
	draw_text(6, "Cycle Actor Type=PgUp/PgDown");
	draw_text(7, "Play=F5");

	// UI buttons
    x := 10.;
    y := 10.;
    k := hud_font_pixel_height;
    r := get_rect(x, y, xx k*5., xx k);
    if button(r, "Save", *hud_theme.button_theme) { editor_save(); }
    r = get_rect(x, y+k, xx k*5., xx k);
    if button(r, "Reload", *hud_theme.button_theme) { editor_reload(); }
}

editor_save :: () {
	print("attempting to save...\n");
	level_save(*editor_level);
	dirty = false;
}

editor_load :: (name : string) {
	success := level_load(name, *editor_level);

	if !success  return;

	assert(name == editor_level.name, "name=% editor=%", name, editor_level.name);
	mode_startup_level = name;
	dirty = false;
}

editor_reload :: () {
	editor_load(editor_level.name);
}

editor_erase :: () {
	array_reset(*editor_level.spawners);
}

editor_new_level :: (name : string) {
	print("Editting new level: %\n", name);
	editor_level.name = name;
	array_reset(*editor_level.spawners);
	mode_startup_level = name;
}

is_cursor_deadzone :: (pos : Vector2) -> bool {
	return pos.x < deadzone.x;
}
