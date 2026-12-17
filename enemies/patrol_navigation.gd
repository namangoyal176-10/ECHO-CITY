extends RefCounted

# Rectangles describe clear floor on the XZ plane, inset from solid walls by
# the robot radius. Adjacent rectangles share or connect boundary edges.
static func install(parent:Node3D, cells:Array[Rect2], elevation:=.04) -> NavigationRegion3D:
	var region:=NavigationRegion3D.new()
	var mesh:=NavigationMesh.new()
	var unique:=PackedVector3Array()
	var polygons:Array[PackedInt32Array]=[]
	for floor in cells:
		var indexes:=PackedInt32Array()
		for corner:Vector2 in [floor.position,Vector2(floor.end.x,floor.position.y),floor.end,Vector2(floor.position.x,floor.end.y)]:
			var vertex:=Vector3(corner.x,elevation,corner.y)
			var index:=unique.find(vertex)
			if index<0:
				index=unique.size()
				unique.append(vertex)
			indexes.append(index)
		polygons.append(indexes)
	mesh.set_vertices(unique)
	for polygon in polygons: mesh.add_polygon(polygon)
	region.navigation_mesh=mesh
	parent.add_child(region)
	return region
