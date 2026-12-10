// lua.jai - 5 April 2026
// clipit prototype

lua_init :: () -> *lua_State {
	print("[LUA] Initializing Runtime\n");
    state := luaL_newstate();
    luaL_openlibs(state);

    // ~~~~~~ Clip API ~~~~~~ 
    //reg : luaL_Reg;
    //reg = luaL_Reg.{ "keyDown", lua_key_down };
    //luaL_register(state, lib, *reg);
//
    //reg = luaL_Reg.{ "getX", lua_get_x };
    //luaL_register(state, lib, *reg);
//
    //reg = luaL_Reg.{ "getY", lua_get_y };
    //luaL_register(state, lib, *reg);
//
    //reg = luaL_Reg.{ "setX", lua_set_x };
    //luaL_register(state, lib, *reg);
//
    //reg = luaL_Reg.{ "setY", lua_set_y };
    //luaL_register(state, lib, *reg);
 //
    //reg = luaL_Reg.{ "customTest", lua_func_test };
    //luaL_register(state, lib, *reg);

    //reg = luaL_Reg.{ "draw", lua_func_draw };
    //luaL_register(state, lib, *reg);
    // ~~~~~ end Clip API ~~~~~ 

    assert(state != null);
    return state;
}

lua_shutdown :: (state : *lua_State) {
    assert(state != null);
    lua_close(state);
    log("[LUA] shutdown\n");
}

lua_run_tests :: () {
    log("[LUA] Testing LUA init() -> test scripts -> shutdown()");

    state := lua_init();

    // Test 1 : load and run a script
    lua_run_script(state, "test.lua");

    // Test 2 : load script, execute a callback w/ return value in that script
    //#if 0 
    {
        lua_run_script(state, "test_callback.lua");
        lua_getfield(state, LUA_GLOBALSINDEX, "on_callback");
        lua_pushinteger(state, 10);
        err := lua_pcall(state, 1, 1, 0);
        if (err != LUA_OK) {
            log("[LUA] error %\n", err);
        }
        else {
            result := lua_tointeger(state, -1);
            log("[LUA] callback returned value: %\n", result);
        }
    }

    lua_shutdown(state);
}

lua_api_register :: (state : *lua_State, name : *u8, func : lua_CFunction) {
    assert(state != null);
    reg := luaL_Reg.{ name, func };
    luaL_register(state, "clip", *reg);
}

lua_run_script :: (state : *lua_State, filename : string) {
    assert(state != null);
    path := tprint("%/%", paths.scripts, filename);
    log("[LUA] run_script=%\n", path);
    buffer, success := read_entire_file(path);

    if !success {
        log_error("[LUA] failed to read script file %\n", path);
    }

    ret := luaL_loadbuffer(state, buffer.data, xx buffer.count, "script");

    if ret != LUA_OK {
        log("[LUA] error %\n", lua_ret_to_string(ret));
        lua_read_error(state);
        return;
    }

    if lua_pcall(state, 0, LUA_MULTRET, 0) != LUA_OK {
        log("[LUA] error EXEC\n");
        lua_read_error(state);
    }
}

lua_read_error :: (state : *lua_State) {
    err : string;
    len : u64;
    err.data = lua_tolstring(state, -1, *len);
    err.count = xx len;
    log("[LUA] exec error %\n", err);
    lua_settop(state, 0);
}

lua_ret_to_string :: (ret : s64) -> string {
    if ret== {
        case LUA_MULTRET;   return "MULTRET";
        case LUA_OK;        return "OK";
        case LUA_YIELD;     return "YIELD";
        case LUA_ERRRUN;    return "ERRRUN";
        case LUA_ERRSYNTAX; return "ERRSYNTAX";
        case LUA_ERRMEM;    return "ERRMEM";
        case LUA_ERRERR;    return "ERRERR";
        case LUA_ERRFILE;   return "ERRFILE";
    }
    return "INVALID";
}

lua_script_update :: (state : *lua_State, dt : float) {
    assert(state != null);

    //@TODO this needs to account for if the .lua doesn't have an update() callback
    // we error here otherwise

    lua_getfield(state, LUA_GLOBALSINDEX, "update");
    lua_pushnumber(state, dt);
    err := lua_pcall(state, 1, 0, 0);
    if (err != LUA_OK) {
        print("error %\n", err);
    }
}

lua_script_begin :: (state : *lua_State) {
    assert(state != null);

    //@TODO this needs to account for if the .lua doesn't have an update() callback
    // we error here otherwise

    lua_getfield(state, LUA_GLOBALSINDEX, "begin");
    err := lua_pcall(state, 0, 0, 0);
    if (err != LUA_OK) {
        print("error %\n", err);
    }
}

#import "Darkmoon";
