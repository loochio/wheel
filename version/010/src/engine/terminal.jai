// terminal.jai
// ~~~~~ Terminal ~~~~~

SYSTEM_TERMINAL :: EngineSystem.{
	name = "terminal",
	proc_init 	= terminal_init,
	proc_deinit = terminal_deinit,
	proc_tick 	= terminal_tick,
	proc_render = (dt : float){},
	flags = .RenderDisabled,
};

TerminalCommand :: struct {
	cmd : string;
	proc : TerminalCmdProc;
}

EngineTerminal :: struct {
	enabled := false;
	cmds : [..] TerminalCommand;
	prompt : string;
	id : s64;

	//@TODO SDL port
	//auto_complete := Auto_Complete.{terminal_cmds_auto_complete, null};
}
terminal : EngineTerminal;

TerminalCmdProc :: #type (args: .. Any);

terminal_cmds_auto_complete :: (input: string, data: *void) -> (results: [] string, longest_match_length: int) {
    results: [..] string;
    longest_match_length := 0;
	for terminal.cmds {
        count := begins_with_count(it.cmd, input);
        if count == input.count {
            array_add(*results, it.cmd);
            longest_match_length = max(longest_match_length, input.count);
        }
        longest_match_length = max(longest_match_length, count);
    }
    return results, longest_match_length;
}

// copied from GetRect/example.jai
begins_with_count :: (str: string, prefix: string) -> int {
    for 0..prefix.count-1 {
        if it >= str.count return it;

        ca := to_lower(str[it]);
        cb := to_lower(prefix[it]);
        if ca != cb return it;
    }
    return prefix.count;
}

terminal_register :: (cmd : string, proc : TerminalCmdProc) {
	// skip duplicates
	for terminal.cmds { 
		if it.cmd == cmd 
			return; 
	}

	result := TerminalCommand.{ cmd, proc };
	array_add(*terminal.cmds, result);
}

terminal_unregister :: (cmd : string)
{
	//@TODO unregister + cleanup
}

terminal_init :: () {
	log("++ terminal init");

	terminal_register("help", (args: .. Any) {
		log("Registered Commands");
		for terminal.cmds {
			log("\t%\n", it.cmd);
		}
	});

	terminal_register("plugin", (args: .. Any) { 
		if args.count == 1 {
			arg := args[0];
			name := tprint("%", arg);
			plugin_init(name); 
		}
	});

	terminal_register("plugin_list", (args: .. Any) { 
		log("Registered plugins:");
		for cfg.plugins {
			log("\t%", it.name);
		}
	});

	terminal_register("assets_reload", (args: .. Any) { 
		assets_deinit();
		assets_init();
	});

	terminal_register("mute", (args: .. Any) { sound_mute_toggle(); });
	terminal_register("fps_limit", (args: .. Any) {  cfg.fps = ifx cfg.fps == -1 then 144 else -1; });

}

terminal_deinit :: () {
	log("-- terminal deinit");

	for terminal.cmds {
		terminal_unregister(it.cmd);
	}
}

terminal_tick :: (dt : float) {
	if input_is_pressed(.F1) { 
		terminal.enabled = !terminal.enabled;
		terminal.id += 1;
		log("terminal [%] id=%", terminal.enabled, terminal.id);
	}

	if !terminal.enabled return;

	if ImGui.Begin("Terminal") {
		// terminal commands
		for terminal.cmds {
			str := to_c_string(it.cmd);
			defer free(str);
			if ImGui.Button(str) {
				it.proc();
			}
		}

		// plugins
		ImGui.NewLine();
		ImGui.Separator();
		ImGui.Text("Plugins");
		for cfg.plugins {
			name := to_c_string(it.name);
			defer free(name);
			if ImGui.Button(name) {
				plugin_init(it.name);
			}
		}
		
		ImGui.End();
	}
}