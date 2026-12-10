// build.jai - GameH
// 27 March 2026
// 
//Start with run.bat to build and launch the game.
// Options
// >run.bat
// >run.bat editor
// >run.bat assets

EXE_NAME := "gamah";
OUTPUT_PATH := "";

TARGET_PLUGIN_GAME :: #string DONE
default_plugin := "game";
DONE

TARGET_PLUGIN_EDITOR :: #string DONE
default_plugin := "editor";
DONE

TARGET_PLUGIN_ASSETS :: #string DONE
default_plugin := "assets";
DONE

DEFINE_DEVELOPER_ON :: #string DONE
DEVELOPER :: true; 
DONE

DEFINE_DEVELOPER_OFF :: #string DONE
DEVELOPER :: false; 
DONE

#run {
	workspace := compiler_create_workspace("Target workspace");
	options := get_build_options(workspace);
	options.output_executable_name = EXE_NAME;
	options.output_path = OUTPUT_PATH;
	set_build_options(options, workspace);

	compiler_begin_intercept(workspace);
    add_build_file("src/main.jai", workspace);
    set_build_options_dc(.{do_output=false});

    // parse for our starting plugin
    args := options.compile_time_command_line;
    set_default_plugin := false;

    // DEVELOPER by default
    dev_define := DEFINE_DEVELOPER_ON;

    for arg: args {
    	print("arg=%\n", arg);
        if arg == {
          case "editor";
          	add_build_string(TARGET_PLUGIN_EDITOR, workspace);
          	print("Building for plugin: [editor]\n");
          	set_default_plugin = true;

         case "assets";
            add_build_string(TARGET_PLUGIN_ASSETS, workspace);
            print("Building for plugin: [assets]\n");
            set_default_plugin = true;

          case "release";
            dev_define = DEFINE_DEVELOPER_OFF;
        }
    }

    if !set_default_plugin {
    	add_build_string(TARGET_PLUGIN_GAME, workspace);
        print("Building for plugin: [game]\n");
    }

    print("Build define [%]\n", dev_define);
    add_build_string(dev_define, workspace);

    compiler_end_intercept(workspace);
};

#import "Basic";
#import "Compiler";