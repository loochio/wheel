/* player.jai - clip player = 
Plays a clip from the beginning.
Lua scripting
	one exists at the root clip

5 April 2026 - prototype

Clip Player - load a clip and play it
*/

player_plugin := EnginePlugin.{
	name = "player",
	proc_init 	= player_init,
	proc_deinit = player_deinit,
	proc_tick 	= player_tick,
	proc_render = player_render,
};

PlayerState :: struct {
	clip : Clip;
	vm : *lua_State; // lua vm state
}
player : PlayerState;

player_init :: () {
	player = .{};
}

player_deinit :: () {
	//clip_end(*player.clip); @CLEAN
    clip_reset(*player.clip);
	lua_shutdown(player.vm);
	player.vm = null;
}

player_init_and_play :: (clip : *Clip) {
	log("player play\n");
	set_plugin(player_plugin.name);
	player_play(clip);
}

player_play :: (clip : *Clip) {
	assert(clip != null);

    //@TODO memcopy the whole clip
	memcpy(*player.clip, clip, size_of(Clip));
    //player.clip = clip;
	
	// ~~~~~~ LUA init ~~~~~~ 
	player.vm = lua_init();
	assert(player.vm != null);

    // ~~~~~~ Script API ~~~~~~ 
    lua_api_register(player.vm, "keyDown", lua_api_key_down);
    lua_api_register(player.vm, "getX", lua_api_get_x);
    lua_api_register(player.vm, "setX", lua_api_set_x);
    lua_api_register(player.vm, "getY", lua_api_get_y);
    lua_api_register(player.vm, "setY", lua_api_set_y);

    lua_api_register(player.vm, "getCameraX", lua_api_get_camera_x);
    lua_api_register(player.vm, "setCameraX", lua_api_set_camera_x);
    lua_api_register(player.vm, "getCameraY", lua_api_get_camera_y);
    lua_api_register(player.vm, "setCameraY", lua_api_set_camera_y);

    //@TODO future APIs
    // onMouseOverBegin
    // onMouseOverEnd
    // onMouseClick
    // goto(int) aka setFrame(int)
    // play(int)
    // stop()
    // ~~~~~ end Clip API ~~~~~ 

    entity_run_script(player.clip, player.vm);
	//@CLEAN lua_run_script(player.vm, player.clip.script);

	lua_script_begin(player.vm);

	player.clip.clipflags |= .RenderWithStageOnly 
        | .RenderStageBG 
        | .RenderStageOutline 
        | .RenderStageOrigin
        | .Playing;

	//clip_begin(*player.clip); @CLEAN
}

player_tick :: (dt : float) { 
	lua_script_update(player.vm, dt);
	//clip_tick(player.clip, dt); @CLEAN

    if is_input_pressed(.F5) set_plugin("editor");
}

player_render :: (dt : float) {
	if !has_flag(*player.clip, .Playing) {
		ui_text_line(1, "ClipIt Player - CLIP NOT SET");
		return;
	}

	clip_render(*player.clip, dt);

	ui_text_line(1, "ClipIt Player");
	ui_text_line(2, "Playing: %", player.clip.guid);
    ui_text_line(3, "[F5] stop", player.clip.guid);
	ui_text_line(4, "~~ Clip Data ~~");
	ui_text_line(5, "Origin: %", player.clip.position);
	ui_text_line(6, "Camera: %", player.clip.camera);
}


lua_api_key_down :: (state : *lua_State) -> (s32) #c_call {
    push_context {
        len : u64;
        key := luaL_checklstring(state, 1, *len);
        key_str : string;
        key_str.data = key;
        key_str.count = cast(s64)len;

        is_down := false;

        if equal(key_str, "up") {
            is_down = is_input_down(.ARROW_UP);
        }
        if equal(key_str, "down") {
            is_down = is_input_down(.ARROW_DOWN);
        }
        if equal(key_str, "right") {
            is_down = is_input_down(.ARROW_RIGHT);
        }
        if equal(key_str, "left") {
            is_down = is_input_down(.ARROW_LEFT);
        }

        lua_pushboolean(state, cast(s32)is_down);
        return 1;
    }
    return 0;
}

lua_api_get_x :: (state : *lua_State) -> (s32) #c_call {
    push_context {
        x := cast(s64)player.clip.position.x;
        lua_pushinteger(state, x);
        return 1;
    }
    return 0;
}

lua_api_set_x :: (state : *lua_State) -> (s32) #c_call {
    push_context {
        x := luaL_checkinteger(state, 1);
        player.clip.position.x = xx x;
    }
    return 0;
}

lua_api_get_y :: (state : *lua_State) -> (s32) #c_call {
    push_context {
        y := cast(s64)player.clip.position.y;
        lua_pushinteger(state, y);
        return 1;
    }
    return 0;
}

lua_api_set_y :: (state : *lua_State) -> (s32) #c_call {
    push_context {
        y := luaL_checkinteger(state, 1);
        player.clip.position.y = xx y;
    }
    return 0;
}

lua_api_get_camera_x :: (state : *lua_State) -> (s32) #c_call {
    push_context {
        x := cast(s64)player.clip.camera.x;
        lua_pushinteger(state, x);
        return 1;
    }
    return 0;
}

lua_api_set_camera_x :: (state : *lua_State) -> (s32) #c_call {
    push_context {
        x := luaL_checkinteger(state, 1);
        player.clip.camera.x = xx x;
    }
    return 0;
}

lua_api_get_camera_y :: (state : *lua_State) -> (s32) #c_call {
    push_context {
        y := cast(s64)player.clip.camera.y;
        lua_pushinteger(state, y);
        return 1;
    }
    return 0;
}

lua_api_set_camera_y :: (state : *lua_State) -> (s32) #c_call {
    push_context {
        y := luaL_checkinteger(state, 1);
        player.clip.camera.y = xx y;
    }
    return 0;
}

