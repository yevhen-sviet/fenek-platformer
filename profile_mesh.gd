extends RefCounted

# A profile ring stores a center, two radii, and the colors at either side.
static func ring(center: Vector3, radii: Vector2, base: Color, accent: Color) -> Dictionary:
	return {"center": center, "radii": radii, "base": base, "accent": accent}

static func mesh_from_profile(profile: Array, sides: int, roughness: float, accent_direction: Vector3) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SUBDIVISIONS := 4
	var last := profile.size() - 1
	var slices := last * SUBDIVISIONS + 1
	var distance := 0.0
	var previous: Vector3 = profile[0].center
	for slice in slices:
		var section := mini(slice / SUBDIVISIONS, last - 1)
		var weight := float(slice - section * SUBDIVISIONS) / SUBDIVISIONS
		var p: Dictionary = profile[maxi(0, section - 1)]
		var a: Dictionary = profile[section]
		var b: Dictionary = profile[section + 1]
		var q: Dictionary = profile[mini(section + 2, last)]
		var center: Vector3 = a.center.cubic_interpolate(b.center, p.center, q.center, weight)
		var radius: Vector2 = a.radii.cubic_interpolate(b.radii, p.radii, q.radii, weight)
		var direction: Vector3 = (b.center - p.center).lerp(q.center - a.center, weight).normalized()
		var radial_x := direction.cross(Vector3.BACK).normalized()
		if radial_x.length_squared() < 0.01:
			radial_x = direction.cross(Vector3.UP).normalized()
		var radial_y := direction.cross(radial_x).normalized()
		var pigment: Color = a.base.lerp(b.base, weight)
		var accent: Color = a.accent.lerp(b.accent, weight)
		distance += previous.distance_to(center)
		previous = center
		for side in range(sides + 1):
			var angle := TAU * float(side % sides) / sides
			var normal := radial_x * cos(angle) + radial_y * sin(angle)
			var variation := sin(angle * 5.0 + distance * 1.4) * 0.52 + cos(angle * 9.0 - distance * 3.8) * 0.48
			var growth := 1.0 + roughness * variation
			var offset := (radial_x * cos(angle) * maxf(0.001, radius.x) + radial_y * sin(angle) * maxf(0.001, radius.y)) * growth
			var mask := smoothstep(0.27, 0.92, normal.dot(accent_direction))
			var tint := pigment.lerp(accent, mask).lightened(maxf(variation, 0.0) * roughness * 0.45)
			surface.set_uv(Vector2(float(side) / sides, distance))
			surface.set_color(tint)
			surface.add_vertex(center + offset)
	var row := sides + 1
	for slice in slices - 1:
		for side in sides:
			var first := slice * row + side
			for corner in [first, first + row, first + 1, first + 1, first + row, first + row + 1]:
				surface.add_index(corner)
	surface.generate_normals()
	surface.generate_tangents()
	return surface.commit()
