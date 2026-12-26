extends Resource
## Compact octree of triangles in bind space. For every joint in a node's
## support, common records the minimum weight shared by *all* its vertices.
@export var vertex_count:int
@export var source_tag:String
@export var centroid:PackedVector3Array
@export var radius:PackedFloat32Array
@export var begin:PackedInt32Array
@export var end:PackedInt32Array
@export var support:PackedInt32Array
@export var joints:PackedInt32Array
@export var common:PackedFloat32Array
@export var faces:PackedInt32Array
