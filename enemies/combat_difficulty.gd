extends RefCounted

const NAMES := ["Easy", "Normal", "Hard"]
const HEALTH := [.80, 1., 1.19]
const DAMAGE := [.68, 1., 1.27]
const REACTION := [.76, 1., 1.24]
const WINDUP := [1.28, 1., .84]
const RECOVERY := [1.25, 1., .77]

static func selection(config: ConfigFile) -> int:
	return clampi(int(config.get_value("Player","Difficulty",1)),0,NAMES.size()-1)
