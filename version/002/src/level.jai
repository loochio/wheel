// levels.jai -- holding templates for spawning levels


// intended to hold an edittable template of actors to spawn at the start
Level :: struct {
	proc_begin : ();

	//spawners : [] ActorSpawner;
}

//@TODO this ties into LevelEditor workflows
ActorSpawner :: struct {
	type : ActorType;
	position : Vector2;
}

level_begin :: (level : *Level) {
	level.proc_begin();

	//for level.spawners {
	//	spawn(it.type, it.position);
	//}
}

level_0 :: Level.{
	proc_begin = () {
		print("Begin level_0\n");

		origin := Vector2.{300,300};
		hero = spawn(.Hero, origin);

		for i: 0..25 {
			for j: 0..12 {
				t := spawn(.Tile, .{i*32., j*32.});
				t.sprite.tint = G_GREY3;
			}
			for j: 13..25 {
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
};
