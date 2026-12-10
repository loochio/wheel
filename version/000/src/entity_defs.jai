// entity_defs.jai


//@TODO use this as a wrapper for game
GameEntity :: struct {
	using entity : *Entity;
	//flags : EntityFlags;
}

EntityType :: enum u32 {
	Chicken;
	Cell;
	Cursor;
}


EntityFlags :: enum_flags u32 {
	PETTABLE :: 0x1;
	DEAD :: 0x2;
}

spawn :: (entity_type : EntityType, pos := Vector2.{0,0}) -> *Entity {
	entity : *Entity; 
	if entity_type == {
		case .Chicken; {
			entity = init_entity("chick/chick.png", pos=pos, size=Vector2.{64,64}, 
				frames=4, play_length=0.25);
			entity.flags |= cast(u32)EntityFlags.PETTABLE;
		}

		case .Cell; {
			entity = init_entity("tile_water_01.png", pos=pos, size=Vector2.{32,32});
			entity.sprite.tint = COLOR_DARK3;
		}

		case .Cursor; {
			entity = init_entity(pos=pos, size=Vector2.{32,32});
		}
	}
	return entity;
}



EmitterType :: enum u32 {
	Generic;
	Death;
	Heal;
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

		    size0 = 0.015;
		    size1 = 0.03;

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

		    color0 = Vector4.{0,1,0,1};//COLOR_LIGHT3;
		    color1 = Vector4.{0,1,0,1};//COLOR_LIGHT2;

		    lifetime0 = 0.1;
		    lifetime1 = 0.2;
		    fadeout_period = 0.12;

		    emitter_lifetime = 1;
    	}
    }
    
    array_add(*live_emitters, emitter);
    return emitter;
}
