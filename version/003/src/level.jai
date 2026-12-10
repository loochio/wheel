// levels.jai -- holding templates for spawning levels


// intended to hold an edittable template of actors to spawn at the start
Level :: struct {
	name : string; // = "Default";
	spawners : [..] ActorSpawner;

	//proc_begin_play : (); @TODO need to figure out how to do these serialized procs
	//proc_begin_edit : (); @CLEAN
}

ActorSpawner :: struct {
	type : ActorType;
	position : Vector2;
}

level_save :: (level : *Level) {
	path := tprint("levels/%.level", level.name);
	builder: String_Builder;
	init_string_builder(*builder);

	// level name
	name_len := cast(*u8)*level.name.count;
	append(*builder, name_len, size_of(s64));
	append(*builder, level.name);

	// level spawners
	count := cast(*u8)*level.spawners.count;
	append(*builder, count, size_of(s64));

	for * level.spawners {
		data := cast(*u8)it;
		append(*builder, data, size_of(ActorSpawner));
	}

	write_entire_file(path, *builder);
	print("Saved %\n", path);
}

level_load :: (name : string, level : *Level) -> bool {
	path := tprint("levels/%.level", name);
	buffer, success := read_entire_file(path);

	if !success {
		print("Failed to load level: %\n", path);
		return false;
	}

	name_len := 0;
	consume_u8_and_length(*buffer, cast(*u8)*name_len, size_of(s64));
	level.name = alloc_string(name_len);
	consume_u8_and_length(*buffer, level.name.data, name_len);

	spawner_len := 0;
	consume_u8_and_length(*buffer, cast(*u8)*spawner_len, size_of(s64));

	// zero-ing our level spawners if any still existed.
	//@TODO potentially sloppy? shouldn't we just have a fresh level from this?
	array_reset(*level.spawners);
	for 0..spawner_len-1 {
		spawner := ActorSpawner.{};
		consume_u8_and_length(*buffer, cast(*u8)*spawner, size_of(ActorSpawner));
		array_add(*level.spawners, spawner);
	}

	print("LOAD attempt: name=% spawner_len=%\n", level.name, spawner_len);
	return true;
}

level_begin_play :: (level : *Level) {
	print("level_begin_play name=%\n", level.name);
	for level.spawners {
		a := spawn(it.type, it.position);
		assert(a != null);
	}
	//level.proc_begin_play(); @CLEAN
}

level_01 :: Level.{
	name = "level_01",
	//proc_begin_play = (){} @CLEAN
};

level_0 :: Level.{
	name = "sandbox",

/*
	proc_begin_play = () {
		print("Begin Play level_0\n");

		origin := Vector2.{300,300};
		hero = spawn(.Hero, origin);

		for i: 0..20 {
			for j: 0..12 {
				t := spawn(.Tile, .{i*32., j*32.});
				t.sprite.tint = G_GREY3;
			}
			for j: 13..15 {
				t := spawn(.Tile_Magma, .{i*32., j*32.});
			}
		}

		r := 100.;
		for 0..10 {
			pos : Vector2;
			pos.x = random_get_within_range(-r,r) + origin.x;
			pos.y = random_get_within_range(-r,r) + origin.y;
			spawn(.Bug, pos);
		}

		spawn(.Stone, .{origin.x + 175, origin.y+30});
		spawn(.Stone, .{origin.x + 175, origin.y-0});
		spawn(.Stone, .{origin.x + 175, origin.y-30});

		{
			o := Vector2.{100,100};
			w := 32.;
			for 0..25 {
				spawn(.Obsidian, .{o.x+w*it, o.y});
			}
			for 0..25 {
				spawn(.Obsidian, .{o.x, o.y+w*it});
			}
			for 0..25 {
				spawn(.Obsidian, .{o.x+w*it, o.y+400});
			}
			for 0..5 {
				spawn(.Obsidian, .{o.x+400, o.y+w*it});
			}
			for 0..5 {
				spawn(.Obsidian, .{o.x+400, o.y + w*it +250});
			}
		}

		spawn(.Bush, .{origin.x-100, origin.y});

		spawn(.ManaGem, .{origin.x-100, origin.y+100});
		spawn(.ManaGem, .{origin.x-100, origin.y+150});
		spawn(.ManaGem, .{origin.x-80, origin.y+100});
		spawn(.ManaGem, .{origin.x-80, origin.y+150});
	}
	*/
};
