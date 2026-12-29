class_name Rig
extends RefCounted
## The bones of a part of a model that bends, as they came out of the file it was modelled in.
## Every piece that is shown gets a skeleton of its own from it.

var skin: Skin

var _names: Array[String] = []
var _parents: Array[int] = []
var _rests: Array[Transform3D] = []


static func of(skeleton: Skeleton3D, its_skin: Skin) -> Rig:
	var rig := Rig.new()
	rig.skin = its_skin
	for bone in skeleton.get_bone_count():
		rig._names.append(skeleton.get_bone_name(bone))
		rig._parents.append(skeleton.get_bone_parent(bone))
		rig._rests.append(skeleton.get_bone_rest(bone))
	return rig


func make_skeleton() -> Skeleton3D:
	var skeleton := Skeleton3D.new()
	for bone in _names.size():
		skeleton.add_bone(_names[bone])
	for bone in _names.size():
		skeleton.set_bone_parent(bone, _parents[bone])
		skeleton.set_bone_rest(bone, _rests[bone])
	skeleton.reset_bone_poses()
	return skeleton
