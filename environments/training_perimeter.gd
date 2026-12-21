extends RefCounted

const AREA := Rect2(-8.64,-18.55,25.10,37.30)

static func contains(at: Vector3) -> bool:
	return AREA.has_point(Vector2(at.x,at.z)) and at.y>=-1.2 and at.y<15.

static func build(city: Node3D) -> void:
	var boundary:=Node3D.new()
	boundary.name="TrainingPerimeter"
	city.add_child(boundary)
	# Both city openings end at visible retaining walls on the existing Relay floor.
	close_gate(city,boundary,Vector3(2.86,0.,18.70),6.62,0.)
	close_gate(city,boundary,Vector3(-8.46,0.,6.05),4.40,PI*.5)
	city.marker("TRAINING PERIMETER",Vector3(2.86,2.66,18.04),Color("#ffd097"),23,PI,boundary,true)
	city.marker("TRAINING PERIMETER",Vector3(-7.91,2.64,6.05),Color("#ffd097"),21,PI*.5,boundary,true)
	city.marker("FREE ROAM VIA SETTINGS",Vector3(2.86,2.22,18.04),Color("#edf7fa"),18,PI,boundary,true)

	# Set dressing beyond the range barriers is visual only.
	city.block(Vector3(2.,-.63,36.),Vector3(72.,.60,37.),"pave",false,boundary)
	city.block(Vector3(-27.,-.63,0.),Vector3(37.,.60,40.),"pave",false,boundary)
	for index in range(9):
		var tall:=8.+float(index*7%6)*2.5
		var x:=-29.+index*7.4
		city.block(Vector3(x,tall*.5,29.+float(index%3)*5.),Vector3(6.1,tall,5.8),"conduit",false,boundary)
		city.block(Vector3(x-2.7,tall*.52,25.98+float(index%3)*5.),Vector3(.18,tall*.69,.13),"steel",false,boundary)
	for index in range(5):
		var tall:=9.+float(index*3%4)*2.3
		city.block(Vector3(-23.-index%2*7.,tall*.5,-12.+index*6.4),Vector3(5.1,tall,5.7),"conduit",false,boundary)

static func close_gate(city: Node3D, parent: Node3D, at: Vector3, width: float, yaw: float) -> void:
	var gate:=Node3D.new()
	gate.position=at
	gate.rotation.y=yaw
	parent.add_child(gate)
	city.block(Vector3(0,1.88,0),Vector3(width,3.76,.64),"conduit",true,gate)
	city.kit("Door_DarkMetal",Vector3(0,1.55,-.38 if yaw==0. else .38),Vector3(width*.83,3.08,.30),0.,gate)
	for x in [-width*.43,width*.43]:
		city.block(Vector3(x,.73,-.55 if yaw==0. else .55),Vector3(.30,1.46,.41),"steel",true,gate)
		city.block(Vector3(x,1.58,-.55 if yaw==0. else .55),Vector3(.27,.23,.26),"amber",false,gate)
