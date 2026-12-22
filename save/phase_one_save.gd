extends RefCounted

const PATH := "user://phase-one.cfg"

func read(path := PATH) -> ConfigFile:
	var config:=ConfigFile.new()
	for candidate in [path,path+".bak",path+".tmp"]:
		if FileAccess.file_exists(candidate) and config.load(candidate)==OK:
			return config
		config.clear()
	return config

func write(config:ConfigFile,path:=PATH) -> Error:
	var temp:=path+".tmp"
	var error:=write_temp(temp,config.encode_to_text())
	if error!=OK: return error
	var primary:=ConfigFile.new()
	if FileAccess.file_exists(path) and primary.load(path)==OK:
		var backup:=path+".bak"
		error=write_temp(backup+".tmp",primary.encode_to_text())
		if error!=OK: return error
		error=replace(backup+".tmp",backup)
		if error!=OK: return error
	return replace(temp,path)

func write_temp(path:String,contents:String) -> Error:
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if file==null: return FileAccess.get_open_error()
	file.store_string(contents)
	file.flush()
	var error:=file.get_error()
	file.close()
	return error

func replace(source:String,destination:String) -> Error:
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(source),ProjectSettings.globalize_path(destination))
