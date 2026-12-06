class_name EarItem
extends RefCounted
## Something removable inside the ear: wax, flakes, hair, a bead, a bug or pus.

enum { SOFT, FLAKE, HARD, PLUG, HAIR, BEAD, BUG, PUS }
enum { ATTACHED, PULLING, CARRIED, GONE }
const NAMES := ["soft wax", "skin flake", "hard wax", "wax plug", "hair", "bead", "bug", "pus"]
const POINTS := [100, 60, 160, 1500, 80, 500, 450, 150]

var type := SOFT
var state := ATTACHED
var s := 0.0          # depth along canal
var ang := 0.0        # angle around canal
var size := 0.07
var hardness := 1.0
var suck := 0.0
var loose := false
var smooth := false
var removed_with := 0
var wobble := 0.0
var soft_base := 0.5     # how squishy this glob is when dry
var press := 0.0         # smoothed dent depth
var jig := Vector3.ZERO  # jelly offset (object space)
var jig_v := Vector3.ZERO
var crack := 0.0
var pull_vis := 0.0
var chips_done := 0
var node: Node3D
var mat: ShaderMaterial
var anchor := Vector3.ZERO     # world position when attached
var carry_offset := Vector3.ZERO
var mass := 1.0
# hair
var hair_pts := PackedVector3Array()
var hair_color := Color(0.3, 0.25, 0.2)
# bug
var bug_dir := 1.0
var leg_phase := 0.0

func blocker() -> bool:
	return (type == PLUG or type == BEAD) and (state == ATTACHED or state == PULLING)

func suckable() -> bool:
	return type == SOFT or type == FLAKE or type == PUS or (type == HARD and hardness < 0.45)

func grabbable_by(tool: int) -> bool:
	if tool == CanalGame.CURETTE:
		return type in [SOFT, FLAKE, HARD, PLUG] or (loose and type != HAIR)
	if tool == CanalGame.TWEEZERS:
		return type in [FLAKE, HARD, HAIR, BEAD, BUG] or (loose and type != PLUG)
	return false

func best_tool() -> int:
	match type:
		SOFT, PUS: return CanalGame.SUCTION
		FLAKE, HAIR, BEAD, BUG: return CanalGame.TWEEZERS
	return CanalGame.CURETTE

## Pull distance (world units) needed to free it, < 0 if it will not budge.
func pull_needed() -> float:
	if loose:
		return 0.02
	match type:
		SOFT: return 0.07 + size * 0.4
		FLAKE: return 0.05
		HARD: return 0.06 + 0.16 * hardness
		PLUG: return -1.0 if hardness > 0.5 else 0.3
		HAIR: return 0.1
		BUG: return 0.04
	return 0.04

func center() -> Vector3:
	return node.global_position if node else anchor

func hit(p: Vector3) -> float:
	if type == HAIR and state != CARRIED:
		var best := 1e9
		for i in range(1, hair_pts.size()):
			var c := Geometry3D.get_closest_point_to_segment(p, hair_pts[i - 1], hair_pts[i])
			best = minf(best, c.distance_to(p))
		return best - 0.03
	return center().distance_to(p) - size * (1.0 - suck * 0.85)

## Current squishiness: water softens hard wax.
func softness() -> float:
	match type:
		HARD, PLUG:
			return lerpf(soft_base, 0.75, clampf(1.0 - hardness, 0.0, 1.0))
	return soft_base

func is_glob() -> bool:
	return type in [SOFT, HARD, PLUG, PUS, FLAKE]
