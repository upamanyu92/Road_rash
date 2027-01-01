# Drifting wisps where the level has enough mist for them (core/look.gd).
class_name Mist
extends MultiMeshInstance3D


static func wanted(look: Dictionary, tier: Dictionary) -> bool: return tier.soft and tier.mist > 0 and look.mist[0] > 0.0024


func setup(look: Dictionary, tier: Dictionary, lab: TexLab) -> void:
	var q := QuadMesh.new()
	q.material = Mats.make("mist", [], {"t_noise": lab.tex.noise, "amount": clampf(look.mist[0] * 62.0, 0.16, 0.55)})
	q.material.render_priority = 1
	Rain._fill(self, q, tier.mist)
