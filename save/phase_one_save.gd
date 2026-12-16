extends RefCounted

# Separate namespace from both the evaluation prototype and the native game.
const PATH := "user://phase-one.cfg"

func read(path := PATH) -> ConfigFile:
	var config := ConfigFile.new()
	config.load(path)
	return config

func write(config: ConfigFile,path := PATH) -> Error:
	var pending:=path+".tmp"
	var error:=config.save(pending)
	if error!=OK: return error
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(pending),ProjectSettings.globalize_path(path))
