class_name BlobMesh
extends RefCounted
## Lumpy sphere meshes for wax, flakes and debris.

static func make(seed_val: int, lumpiness := 0.25, flat := 1.0, rings := 18, segs := 28, flake := false) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = seed_val
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 1.6 if not flake else 2.2
	n.fractal_octaves = 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rings + 1:
		var v := float(i) / rings
		var phi := v * PI
		for j in segs + 1:
			var u := float(j) / segs
			var th := u * TAU
			var dir := Vector3(sin(phi) * cos(th), cos(phi), sin(phi) * sin(th))
			var r := 1.0 + n.get_noise_3dv(dir * 1.3) * lumpiness * 2.0
			var p := dir * r
			p.y *= flat
			if flake:
				p.y = p.y * 0.12 + (p.x * p.x + p.z * p.z) * 0.25 + n.get_noise_2d(p.x * 3.0, p.z * 3.0) * 0.06
			st.set_uv(Vector2(u, v))
			st.add_vertex(p)
	for i in rings:
		for j in segs:
			var a := i * (segs + 1) + j
			var b := a + segs + 1
			st.add_index(a); st.add_index(b); st.add_index(a + 1)
			st.add_index(a + 1); st.add_index(b); st.add_index(b + 1)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()
