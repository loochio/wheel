// assets.jai - game specifc textures
// 1 Sept 2025 Game B textures


// ~~~~~~~~~~~ textures ~~~~~~~~~~~ 

Texture_ID :: enum s64 {
	Hero;
	Bug;
	Corpse;
	Tile_01;

	COUNT;
}

init_textures :: () {
	load :: (_id : Texture_ID, _name : string) {
		textures[_id] = .{ id=xx _id, name=_name };
		textures[_id].loaded = load_texture(_name, *textures[_id].texture);
		assert(textures[_id].loaded);
	}

	load(.Hero, 	"hero/hero.png");
	load(.Bug, 		"bug/bug.png");
	load(.Corpse, 	"corpse/corpse.png");
	load(.Tile_01, 	"tile_water_01.png");
}

textures : [Texture_ID.COUNT] TextureAsset;

get_texture :: (id : Texture_ID) -> *TextureAsset{
	return *textures[id];
}


// ~~~~~~~~~~~ sfx ~~~~~~~~~~~ 


Sfx_ID :: enum s64 {
	Pause;
	RoundBegin;
	RoundComplete;
	Death;
	Hit;
	Dodge;

	COUNT;
}

init_sound :: () {
	load :: (_id : Sfx_ID, _name : string) {
		sfx_assets[_id] = .{ id=xx _id, name=_name};
		sfx_assets[_id].data = load_sound(_name);
    	assert(sfx_assets[_id].data.loaded, "Sound failed to load: %", _name);
	}

	sound_player_init(.{update_from_a_thread = true});

	load(.Pause, 			"e16_Text_1.wav");
	load(.RoundBegin, 		"e16_Fruit_collect_1.wav");
	load(.RoundComplete, 	"e16_Big_Egg_collect_1.wav");
	load(.Death, 			"e16_Boss_hit_1.wav");
	load(.Hit, 				"e16_Hit_damage_1.wav");
	load(.Dodge, 			"e16_Jump_1.wav");
}

sfx_assets : [Sfx_ID.COUNT] SfxAsset; 

play_sound :: (id : Sfx_ID) -> *Sound_Stream {
	return play_sound(*sfx_assets[id].data);
}

// ~~~~~~~~~~~ vfx ~~~~~~~~~~~ 


EmitterType :: enum u32 {
	Generic;
	Death;
	Heal;
	Dodge;
}

spawn :: (emitter_type : EmitterType, pos := Vector2.{0,0}) -> *Particle_Emitter{
	emitter := New(Particle_Emitter);
    using emitter;
    position = pos;

    if emitter_type == {
    	case .Generic; {
    		particles_per_second = 10;
    		velocity = Vector2.{0,100};
    		theta0 = TAU * 0.6;
		    theta1 = TAU * 0.9;
		    drag0 = 0.9;
		    drag1 = 0.97;

		    size0 = 0.001;
		    size1 = 0.03;

		    color0 = COLOR_LIGHT4;
		    color1 = COLOR_DARK2;

		    lifetime0 = 0.1;
		    lifetime1 = 0.25;
		    emitter_lifetime = 1;

		    fadeout_period = 0.12;
    	}

    	case .Death; {
    		particles_per_second = 10;
    		velocity = Vector2.{0,100};
    		theta0 = TAU * 0.6;
		    theta1 = TAU * 0.9;
		    drag0 = 0.9;
		    drag1 = 0.97;

		    size0 = 0.04;
		    size1 = 0.06;

		    color0 = COLOR_LIGHT;
		    color1 = COLOR_DARK3;

		    lifetime0 = 0.1;
		    lifetime1 = 0.2;
		    fadeout_period = 0.12;

		    emitter_lifetime = 1;
    	}

    	case .Heal; {
    		particles_per_second = 10;
    		velocity = Vector2.{0,100};
    		theta0 = TAU * 0.6;
		    theta1 = TAU * 0.9;
		    drag0 = 0.9;
		    drag1 = 0.97;

		    size0 = 0.015;
		    size1 = 0.03;

		    color0 = COLOR_LIGHT3;
		    color1 = COLOR_LIGHT2;

		    lifetime0 = 0.1;
		    lifetime1 = 0.2;
		    fadeout_period = 0.12;

		    emitter_lifetime = 1;
    	}

		case .Dodge; {
    		particles_per_second = 10;
    		theta0 = TAU * 0.6;
		    theta1 = TAU * 0.9;
		    drag0 = 0.9;
		    drag1 = 0.97;
		    size0 = 0.04;
		    size1 = 0.055;
		    color0 = COLOR_LIGHT3;
		    color1 = COLOR_LIGHT2;
		    lifetime0 = 0.1;
		    lifetime1 = 0.2;
		    fadeout_period = 0.12;
    	}
    }
    
    array_add(*live_emitters, emitter);
    return emitter;
}

