// paths.jai - handle runtime filepaths 

SYSTEM_PATHS :: EngineSystem.{
	name = "paths",
	proc_init 	= paths_init,
	proc_deinit = paths_deinit,
	proc_tick 	= (dt : float){},
	proc_render = (dt : float){},
	flags = .TickDisabled | .RenderDisabled,
};

EnginePaths :: struct {
	exe 	: string;
	root 	: string;
	asset 	: string;
	img 	: string;
}
paths := EnginePaths.{};

paths_init :: () {
	log("++ paths initializing");

	//@TODO lots to be desired here
	// Folder names can be pulled from an .ini file.
	// Create that folder if it does not exist

	paths.exe = get_path_of_running_executable();
	paths.root = path_strip_filename(paths.exe);
	paths.asset = join(paths.root, cfg.asset_folder);
	paths.img = join(paths.asset, cfg.img_folder);
}

paths_deinit :: () {
	log("++ paths deinitializing");
}