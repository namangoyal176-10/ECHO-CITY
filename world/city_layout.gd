extends RefCounted

const RELAY := Rect2(-8.95,-19.02,25.14,39.04)
const MARKET := Rect2(-16,19,40,54)
const RESIDENTIAL := Rect2(-60,0,44,40)
const LINK := Rect2(-16.3,4.02,8.5,4.16)
const AREAS := {&"relay": RELAY, &"market": MARKET, &"residential": RESIDENTIAL}
const NAMES := {&"relay": "Relay Exchange", &"market": "Meridian Market", &"residential": "Lantern Court"}
const SCENES := {
	&"market": "res://world/meridian_market.tscn",
	&"residential": "res://world/lantern_court.tscn",
}
const FUTURE := {
	"Industrial":Vector2(24,54), "Research":Vector2(10,73),
	"Hospital":Vector2(-60,22), "Metro":Vector2(-28,40),
	"NEXUS HQ":Vector2(0,-19), "Dead Zone":Vector2(-47,0),
}
const ROADS := [
	[Vector2(0,-18),Vector2(0,15),Vector2(3.25,19),Vector2(3.25,71)],
	[Vector2(24,32),Vector2(-34,32),Vector2(-34,6),Vector2(-8,6)],
	[Vector2(-14,51),Vector2(23,51)],
	[Vector2(-57,16),Vector2(-18,16)],
]
const POINTS := {
	"Uplink":Vector2(0,5.6),"Exchange":Vector2(0,-5),
	"Market station":Vector2(3,36),"Dispatch Depot":Vector2(13,43),
	"Lantern shelter":Vector2(-36,11),"Apartment":Vector2(-46,20),
}
const MARKET_ENTRY:=Vector3(3.25,0.,18.75)
const RESIDENTIAL_ENTRY:=Vector3(-15.95,0.,6.1)
const SHARED_ENTRY:=Vector3(-16.,0.,32.)
const MARKET_CHECKPOINT:=Vector3(3.1,.05,37.2)
const HOME_CHECKPOINT:=Vector3(-35.,.05,14.)
const MARKET_FUSE:=Vector3(15.0,.65,46.8)
const MARKET_PANEL:=Vector3(18.,.62,42.7)
const MARKET_DATA:=Vector3(17.58,3.26,48.93)
const HOME_ACCESS:=Vector3(-49.5,.72,25.)
const HOME_STASH:=Vector3(-48.7,-2.12,9.24)
const HOME_HATCH:=Vector3(-43.36,.62,14.72)

static func area_for(point: Vector2) -> StringName:
	if RESIDENTIAL.has_point(point): return &"residential"
	if MARKET.has_point(point): return &"market"
	if RELAY.has_point(point) or LINK.has_point(point): return &"relay"
	return &""

static func valid(at: Vector3) -> bool:
	var area:=area_for(Vector2(at.x,at.z))
	return area!=&"" and at.y>=(-4.3 if area==&"residential" else -1.2) and at.y<15.

static func separation(point: Vector2, region: Rect2) -> float:
	return point.distance_to(point.clamp(region.position,region.end))
