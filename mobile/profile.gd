extends RefCounted

const CONTROL={
	&"TouchSize":[.8,1.25,.05,1.,"Touch button size"],
	&"TouchOpacity":[.35,1.,.05,.78,"Touch opacity"],
	&"TouchPosition":[0.,1.,.05,0.,"Raise touch controls"],
	&"TouchInset":[0.,1.,.05,0.,"Bring touch clusters inward"],
	&"AutoSprint":[0.,1.,1.,0.,"Automatic sprint"],
	&"RotateMap":[0.,1.,1.,0.,"Rotate minimap with heading"],
	&"AimAssist":[0.,1.,.05,.28,"Aim assistance"],
}
const VIDEO={
	&"Resolution":[.75,1.,.05,.90,"Render resolution"],
	&"Shadows":[0.,2.,1.,0.,"Shadows (off / sun / full)"],
	&"Distance":[100.,320.,20.,180.,"Render distance (m)"],
	&"Vegetation":[0.,2.,1.,1.,"Vegetation detail"],
	&"EffectsQuality":[0.,2.,1.,0.,"Effects quality"],
	&"FPS":[30.,60.,30.,30.,"Frame-rate cap"],
}
const PRESETS=[
	[.80,0.,140.,0.,0.,30.],
	[.90,1.,180.,1.,1.,30.],
	[1.,2.,300.,2.,2.,60.],
]

static func read_into(config:ConfigFile,values:Dictionary) -> void:
	var quality:=clampi(int(values[&"Quality"]),0,2)
	var preset:Array=PRESETS[quality]
	var index:=0
	for key in VIDEO:
		var value:float=config.get_value("Mobile",key,preset[index])
		if key==&"Resolution" and value<.75: value=preset[index]
		values[key]=bounded(key,value)
		index+=1
	for key in CONTROL:
		values[key]=bounded(key,config.get_value("Mobile",key,CONTROL[key][3]))

static func bounded(key:StringName,value:float) -> float:
	var rule:Array=VIDEO.get(key,CONTROL.get(key,[]))
	return clampf(value,rule[0],rule[1])
