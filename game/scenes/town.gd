@tool
extends Node3D

## Фэнтези-средневековый город. Детализация: кладка стен курсами, фахверк,
## окна с рамами/ставнями, двери, черепичные крыши с эркерами и трубами,
## зубцы на стенах, бойницы, парадная лестница к замку на холме.
## Объём даётся запечённым в вершинные цвета направленным затенением.

@export var world_seed := 777
@export var town_radius := 80.0
@export var road_width := 7.5
@export var plaza_radius := 17.0
@export var ring_radius := 44.0
@export var house_count := 54

const SUN_DIR := Vector3(0.40, 0.76, 0.32)

const WALL_COLORS := [
	Color(0.90, 0.86, 0.74), Color(0.84, 0.78, 0.64), Color(0.78, 0.71, 0.58),
	Color(0.93, 0.90, 0.82), Color(0.72, 0.66, 0.55),
]
const TIMBER := Color(0.30, 0.20, 0.13)
const ROOF_COLORS := [
	Color(0.47, 0.17, 0.14), Color(0.36, 0.24, 0.18), Color(0.26, 0.31, 0.34),
	Color(0.42, 0.30, 0.20), Color(0.30, 0.24, 0.22),
]
const STONE := Color(0.62, 0.60, 0.55)
const STONE_DK := Color(0.46, 0.44, 0.40)
const GLOW := Color(1.0, 0.76, 0.42)
const BANNER_COLORS := [
	Color(0.62, 0.13, 0.13), Color(0.16, 0.22, 0.52), Color(0.18, 0.42, 0.20),
	Color(0.52, 0.42, 0.12), Color(0.42, 0.16, 0.44),
]

const TERRAIN_STEP := 4.0
const TERRAIN_HALF := 128.0
const CASTLE_CENTER := Vector2(0.0, -74.0)
const CASTLE_HILL_H := 5.0

var _rng := RandomNumberGenerator.new()
var _st_stone := SurfaceTool.new()
var _st_wood := SurfaceTool.new()
var _st_glow := SurfaceTool.new()
var _st_water := SurfaceTool.new()
var _st_paving := SurfaceTool.new()
var _st_leaf := SurfaceTool.new()
var _colliders: Array = []
var _house_positions: Array[Vector3] = []
var _terrain := PackedFloat32Array()
var _terrain_w := 0

var _mat_grass: StandardMaterial3D
var _mat_stone: StandardMaterial3D
var _mat_wood: StandardMaterial3D
var _mat_glow: StandardMaterial3D
var _mat_water: StandardMaterial3D
var _mat_paving: StandardMaterial3D
var _mat_leaf: StandardMaterial3D


func _ready() -> void:
	if get_node_or_null("Stone") != null:
		return
	_rng.seed = world_seed
	_make_materials()
	for st in [_st_stone, _st_wood, _st_glow, _st_water, _st_paving, _st_leaf]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_build_terrain()
	_build_plaza_and_roads()
	_build_fountain()
	_build_plaza_decor()
	_build_market()
	_build_lanterns()
	_build_houses()
	_build_cathedral(Vector3(54.0, 0.0, -6.0))
	_build_guildhall(Vector3(-52.0, 0.0, -8.0))
	_build_tavern(Vector3(6.0, 0.0, 48.0))
	_build_castle()
	_build_castle_stairs()
	_build_greenery()
	_build_wall()
	_commit()
	if not Engine.is_editor_hint():
		_build_collision()
		print("[town] ready: %d colliders" % _colliders.size())


func _make_materials() -> void:
	_mat_grass = StandardMaterial3D.new()
	_mat_grass.albedo_color = Color(0.22, 0.34, 0.17)
	_mat_grass.roughness = 1.0
	_mat_grass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	var ntex := NoiseTexture2D.new()
	ntex.width = 256
	ntex.height = 256
	ntex.seamless = true
	ntex.noise = noise
	_mat_grass.albedo_texture = ntex
	_mat_grass.uv1_scale = Vector3(140.0, 140.0, 1.0)

	# unshaded + запечённое затенение в вершинных цветах (см. _tri)
	_mat_stone = _flat_mat()
	_mat_wood = _flat_mat()
	_mat_paving = _flat_mat()
	_mat_glow = _flat_mat()
	_mat_glow.emission_enabled = true
	_mat_glow.emission = Color(1.0, 0.72, 0.4)
	_mat_glow.emission_energy_multiplier = 2.4
	_mat_water = _flat_mat()
	_mat_water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_leaf = _flat_mat()


func _flat_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# ---------------------------------------------------------------- примитивы

func _shade(n: Vector3, col: Color) -> Color:
	var b := 0.58 + 0.46 * maxf(0.0, n.dot(SUN_DIR))
	return Color(col.r * b, col.g * b, col.b * b, col.a)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a)
	if n.length_squared() > 0.0:
		n = n.normalized()
	var s := _shade(n, col)
	st.set_normal(n); st.set_color(s); st.add_vertex(a)
	st.set_normal(n); st.set_color(s); st.add_vertex(b)
	st.set_normal(n); st.set_color(s); st.add_vertex(c)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	_tri(st, a, b, c, col)
	_tri(st, a, c, d, col)


func _box(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var p000 := xf * Vector3(-h.x, -h.y, -h.z)
	var p100 := xf * Vector3(h.x, -h.y, -h.z)
	var p110 := xf * Vector3(h.x, h.y, -h.z)
	var p010 := xf * Vector3(-h.x, h.y, -h.z)
	var p001 := xf * Vector3(-h.x, -h.y, h.z)
	var p101 := xf * Vector3(h.x, -h.y, h.z)
	var p111 := xf * Vector3(h.x, h.y, h.z)
	var p011 := xf * Vector3(-h.x, h.y, h.z)
	_quad(st, p001, p101, p111, p011, col)
	_quad(st, p100, p000, p010, p110, col)
	_quad(st, p101, p100, p110, p111, col)
	_quad(st, p000, p001, p011, p010, col)
	_quad(st, p010, p011, p111, p110, col)
	_quad(st, p000, p100, p101, p001, col)


## Кладка: стена из нескольких курсов со слегка разными оттенками.
func _stonewall(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color, courses: int) -> void:
	var ch := size.y / float(courses)
	for k in courses:
		var t := float(k) / float(maxi(1, courses - 1))
		var shade := col.lerp(Color(1, 1, 1), 0.05 - 0.10 * absf(sin(float(k) * 1.7)))
		shade = shade.lerp(Color(0.2, 0.2, 0.2), t * 0.10)
		var local := Vector3(0.0, -size.y * 0.5 + ch * (float(k) + 0.5), 0.0)
		_box(st, Transform3D(xf.basis, xf.origin + xf.basis * local), Vector3(size.x, ch * 0.97, size.z), shade)


func _prism(st: SurfaceTool, xf: Transform3D, size: Vector3, ridge_axis_x: bool, col: Color) -> void:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var sy := size.y
	var b0 := xf * Vector3(-hx, 0.0, -hz)
	var b1 := xf * Vector3(hx, 0.0, -hz)
	var b2 := xf * Vector3(hx, 0.0, hz)
	var b3 := xf * Vector3(-hx, 0.0, hz)
	var gable := col.darkened(0.12)
	if ridge_axis_x:
		var r0 := xf * Vector3(-hx, sy, 0.0)
		var r1 := xf * Vector3(hx, sy, 0.0)
		_quad(st, b0, r0, r1, b1, col)
		_quad(st, b3, b2, r1, r0, col)
		_tri(st, b1, r1, b2, gable)
		_tri(st, b3, r0, b0, gable)
	else:
		var q0 := xf * Vector3(0.0, sy, -hz)
		var q1 := xf * Vector3(0.0, sy, hz)
		_quad(st, b3, q1, q0, b0, col)
		_quad(st, b1, q0, q1, b2, col)
		_tri(st, b0, q0, b1, gable)
		_tri(st, b3, b2, q1, gable)


## Крыша из курсов черепицы (горизонтальные ряды вдоль ската).
func _roof(st: SurfaceTool, xf: Transform3D, size: Vector3, ridge_axis_x: bool, col: Color, rows: int) -> void:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var sy := size.y
	var gable := col.darkened(0.14)
	if ridge_axis_x:
		for r in rows:
			var t0 := float(r) / float(rows)
			var t1 := float(r + 1) / float(rows)
			var shade := col.lerp(Color(1, 1, 1), 0.06 * float(r % 2))
			var zA0 := -hz * (1.0 - t0)
			var zA1 := -hz * (1.0 - t1)
			var y0 := sy * t0
			var y1 := sy * t1
			_quad(st, xf * Vector3(-hx, y0, zA0), xf * Vector3(hx, y0, zA0), xf * Vector3(hx, y1, zA1), xf * Vector3(-hx, y1, zA1), shade)
			var zB0 := hz * (1.0 - t0)
			var zB1 := hz * (1.0 - t1)
			_quad(st, xf * Vector3(hx, y0, zB0), xf * Vector3(-hx, y0, zB0), xf * Vector3(-hx, y1, zB1), xf * Vector3(hx, y1, zB1), shade)
		_tri(st, xf * Vector3(hx, 0, -hz), xf * Vector3(hx, sy, 0), xf * Vector3(hx, 0, hz), gable)
		_tri(st, xf * Vector3(-hx, 0, hz), xf * Vector3(-hx, sy, 0), xf * Vector3(-hx, 0, -hz), gable)
	else:
		for r in rows:
			var t0 := float(r) / float(rows)
			var t1 := float(r + 1) / float(rows)
			var shade := col.lerp(Color(1, 1, 1), 0.06 * float(r % 2))
			var xA0 := -hx * (1.0 - t0)
			var xA1 := -hx * (1.0 - t1)
			var y0 := sy * t0
			var y1 := sy * t1
			_quad(st, xf * Vector3(xA0, y0, -hz), xf * Vector3(xA0, y0, hz), xf * Vector3(xA1, y1, hz), xf * Vector3(xA1, y1, -hz), shade)
			var xB0 := hx * (1.0 - t0)
			var xB1 := hx * (1.0 - t1)
			_quad(st, xf * Vector3(xB0, y0, hz), xf * Vector3(xB0, y0, -hz), xf * Vector3(xB1, y1, -hz), xf * Vector3(xB1, y1, hz), shade)
		_tri(st, xf * Vector3(-hx, 0, -hz), xf * Vector3(0, sy, -hz), xf * Vector3(hx, 0, -hz), gable)
		_tri(st, xf * Vector3(hx, 0, hz), xf * Vector3(0, sy, hz), xf * Vector3(-hx, 0, hz), gable)


func _pyramid(st: SurfaceTool, xf: Transform3D, size: Vector3, col: Color) -> void:
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	var b0 := xf * Vector3(-hx, 0.0, -hz)
	var b1 := xf * Vector3(hx, 0.0, -hz)
	var b2 := xf * Vector3(hx, 0.0, hz)
	var b3 := xf * Vector3(-hx, 0.0, hz)
	var ap := xf * Vector3(0.0, size.y, 0.0)
	_tri(st, b3, b2, ap, col)
	_tri(st, b1, b0, ap, col)
	_tri(st, b2, b1, ap, col)
	_tri(st, b0, b3, ap, col)


func _sphere(st: SurfaceTool, cx: float, cy: float, cz: float, r: float, rings: int, segs: int, col: Color) -> void:
	var c := Vector3(cx, cy, cz)
	for j in rings:
		var phi0 := -PI * 0.5 + PI * float(j) / float(rings)
		var phi1 := -PI * 0.5 + PI * float(j + 1) / float(rings)
		for i in segs:
			var u0 := TAU * float(i) / float(segs)
			var u1 := TAU * float(i + 1) / float(segs)
			var p00 := c + Vector3(cos(phi0) * cos(u0), sin(phi0), cos(phi0) * sin(u0)) * r
			var p01 := c + Vector3(cos(phi0) * cos(u1), sin(phi0), cos(phi0) * sin(u1)) * r
			var p10 := c + Vector3(cos(phi1) * cos(u0), sin(phi1), cos(phi1) * sin(u0)) * r
			var p11 := c + Vector3(cos(phi1) * cos(u1), sin(phi1), cos(phi1) * sin(u1)) * r
			_quad(st, p00, p10, p11, p01, col)


func _cyl(st: SurfaceTool, cx: float, cz: float, y0: float, r: float, h: float, segs: int, col: Color, cap := true) -> void:
	var y1 := y0 + h
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p0 := Vector3(cx + cos(a0) * r, y0, cz + sin(a0) * r)
		var p1 := Vector3(cx + cos(a1) * r, y0, cz + sin(a1) * r)
		var p2 := Vector3(cx + cos(a1) * r, y1, cz + sin(a1) * r)
		var p3 := Vector3(cx + cos(a0) * r, y1, cz + sin(a0) * r)
		_quad(st, p0, p3, p2, p1, col)
	if cap:
		_disc(st, cx, cz, r, y1, segs, col)


func _cone(st: SurfaceTool, cx: float, cz: float, y0: float, r: float, h: float, segs: int, col: Color) -> void:
	var ap := Vector3(cx, y0 + h, cz)
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		_tri(st, Vector3(cx + cos(a0) * r, y0, cz + sin(a0) * r), ap, Vector3(cx + cos(a1) * r, y0, cz + sin(a1) * r), col)


func _rect(st: SurfaceTool, x0: float, z0: float, x1: float, z1: float, y: float, col: Color) -> void:
	_quad(st, Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1), col)


func _disc(st: SurfaceTool, cx: float, cz: float, r: float, y: float, segs: int, col: Color) -> void:
	var c := Vector3(cx, y, cz)
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		_tri(st, c, Vector3(cx + cos(a1) * r, y, cz + sin(a1) * r), Vector3(cx + cos(a0) * r, y, cz + sin(a0) * r), col)


func _ring(st: SurfaceTool, cx: float, cz: float, r0: float, r1: float, y: float, segs: int, col: Color) -> void:
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		_quad(st,
			Vector3(cx + cos(a0) * r0, y, cz + sin(a0) * r0),
			Vector3(cx + cos(a1) * r0, y, cz + sin(a1) * r0),
			Vector3(cx + cos(a1) * r1, y, cz + sin(a1) * r1),
			Vector3(cx + cos(a0) * r1, y, cz + sin(a0) * r1), col)


## Зубцы (мерлоны) вдоль отрезка стены.
func _merlons(st: SurfaceTool, p0: Vector3, p1: Vector3, y: float, mh: float, mw: float, gap: float, t: float, col: Color) -> void:
	var dir := p1 - p0
	var L := dir.length()
	if L < 0.001:
		return
	dir /= L
	var yaw := atan2(dir.x, dir.z)
	var n := maxi(1, int(L / (mw + gap)))
	for i in n:
		var c := p0 + dir * (gap * 0.5 + float(i) * (mw + gap) + mw * 0.5)
		_box(st, Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, y + mh * 0.5, c.z)), Vector3(t, mh, mw), col)


# ------------------------------------------------------------------ рельеф

func _height(x: float, z: float) -> float:
	var h := 0.0
	var d := Vector2(x - CASTLE_CENTER.x, z - CASTLE_CENTER.y).length()
	if d < 34.0:
		h = CASTLE_HILL_H * clampf((34.0 - d) / 14.0, 0.0, 1.0)
	var r := Vector2(x, z).length()
	if r > 92.0:
		var t := clampf((r - 92.0) / 55.0, 0.0, 1.0)
		h = maxf(h, 16.0 * t * t)
		h += sin(x * 0.05) * cos(z * 0.045) * 2.0 * t
	return h


func _build_terrain() -> void:
	var w := int(2.0 * TERRAIN_HALF / TERRAIN_STEP) + 1
	_terrain_w = w
	_terrain = PackedFloat32Array()
	_terrain.resize(w * w)
	for iz in w:
		var z := -TERRAIN_HALF + float(iz) * TERRAIN_STEP
		for ix in w:
			var x := -TERRAIN_HALF + float(ix) * TERRAIN_STEP
			_terrain[iz * w + ix] = _height(x, z)

	var mi := MeshInstance3D.new()
	mi.name = "Terrain"
	mi.mesh = _terrain_mesh(w)
	mi.material_override = _mat_grass
	add_child(mi)

	var body := StaticBody3D.new()
	body.name = "TerrainCollision"
	var cs := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = w
	hm.map_depth = w
	hm.map_data = _terrain
	cs.shape = hm
	cs.scale = Vector3(TERRAIN_STEP, 1.0, TERRAIN_STEP)
	body.add_child(cs)
	add_child(body)


func _terrain_mesh(w: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grass := Color(0.30, 0.42, 0.20)
	var rock := Color(0.44, 0.42, 0.38)
	for iz in w - 1:
		for ix in w - 1:
			var x0 := -TERRAIN_HALF + float(ix) * TERRAIN_STEP
			var z0 := -TERRAIN_HALF + float(iz) * TERRAIN_STEP
			var x1 := x0 + TERRAIN_STEP
			var z1 := z0 + TERRAIN_STEP
			var h00 := _terrain[iz * w + ix]
			var h10 := _terrain[iz * w + ix + 1]
			var h01 := _terrain[(iz + 1) * w + ix]
			var h11 := _terrain[(iz + 1) * w + ix + 1]
			var avg := (h00 + h10 + h01 + h11) * 0.25
			var col := rock.lerp(grass, clampf(1.0 - avg / 6.0, 0.0, 1.0))
			_quad(st, Vector3(x0, h00, z0), Vector3(x1, h10, z0), Vector3(x1, h11, z1), Vector3(x0, h01, z1), col)
	return st.commit()


# ------------------------------------------------------------------- сцена

func _build_plaza_and_roads() -> void:
	var stone := Color(0.54, 0.53, 0.49)
	var road := Color(0.47, 0.46, 0.43)
	var half := road_width * 0.5
	var ext := town_radius + 4.0
	_disc(_st_paving, 0.0, 0.0, plaza_radius, 0.05, 48, stone)
	_rect(_st_paving, -ext, -half, ext, half, 0.10, road)
	_rect(_st_paving, -half, 0.0, half, ext, 0.10, road)
	_rect(_st_paving, -half, -40.0, half, 0.0, 0.10, road)
	_ring(_st_paving, 0.0, 0.0, ring_radius - half, ring_radius + half, 0.16, 80, road)


func _build_fountain() -> void:
	_cyl(_st_stone, 0.0, 0.0, 0.0, 4.2, 0.7, 40, STONE_DK)
	_cyl(_st_stone, 0.0, 0.0, 0.7, 3.6, 0.6, 36, STONE)
	_disc(_st_water, 0.0, 0.0, 3.35, 1.31, 36, Color(0.24, 0.52, 0.78, 0.85))
	_cyl(_st_stone, 0.0, 0.0, 1.3, 0.7, 2.2, 20, STONE)
	_cyl(_st_stone, 0.0, 0.0, 3.5, 2.0, 0.35, 28, STONE)
	_disc(_st_water, 0.0, 0.0, 1.8, 3.86, 28, Color(0.28, 0.58, 0.86, 0.85))
	_cyl(_st_stone, 0.0, 0.0, 3.85, 0.45, 1.6, 14, STONE)
	for i in 8:
		var a := TAU * float(i) / 8.0
		var rx := cos(a) * 3.0
		var rz := sin(a) * 3.0
		_cyl(_st_stone, rx, rz, 1.3, 0.16, 1.2, 8, STONE, false)
		_cone(_st_water, rx, rz, 2.5, 0.28, 0.9, 8, Color(0.4, 0.7, 0.95, 0.8))
	var crystal := Node3D.new()
	crystal.name = "Crystal"
	add_child(crystal)
	crystal.position = Vector3(0.0, 7.2, 0.0)
	var cmesh := MeshInstance3D.new()
	var gem := PrismMesh.new()
	gem.size = Vector3(1.1, 2.0, 1.1)
	gem.left_to_right = 0.5
	cmesh.mesh = gem
	cmesh.rotation = Vector3(0.0, deg_to_rad(22.0), deg_to_rad(12.0))
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled;\nuniform vec3 core : source_color = vec3(0.35, 0.85, 1.0);\nuniform vec3 edge : source_color = vec3(0.9, 0.6, 1.0);\nvoid fragment() {\n\tfloat m = pow(1.0 - abs(UV.x - 0.5) * 2.0, 1.5);\n\tvec3 c = mix(edge, core, m) * (1.1 + 0.35 * sin(TIME * 2.0));\n\tALBEDO = c;\n\tEMISSION = c * 1.4;\n\tALPHA = 0.92;\n}"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	cmesh.material_override = sm
	crystal.add_child(cmesh)
	var light := OmniLight3D.new()
	light.light_color = Color(0.5, 0.85, 1.0)
	light.light_energy = 2.4
	light.omni_range = 28.0
	light.shadow_enabled = false
	crystal.add_child(light)
	_cyl(_st_stone, 0.0, 0.0, 5.45, 0.35, 1.0, 10, STONE)
	_colliders.append({"pos": Vector3(0.0, 0.9, 0.0), "size": Vector3(8.4, 1.8, 8.4)})


func _build_plaza_decor() -> void:
	var n_col := 16
	for i in n_col:
		var a := TAU * float(i) / float(n_col)
		var x := cos(a) * (plaza_radius - 0.8)
		var z := sin(a) * (plaza_radius - 0.8)
		_cyl(_st_stone, x, z, 0.05, 0.42, 5.4, 12, STONE)
		_box(_st_stone, Transform3D(Basis(), Vector3(x, 5.55, z)), Vector3(1.3, 0.4, 1.3), STONE_DK)
		if i % 2 == 0:
			var fx := cos(a) * (plaza_radius - 3.6)
			var fz := sin(a) * (plaza_radius - 3.6)
			_cyl(_st_stone, fx, fz, 0.05, 1.1, 0.4, 12, STONE_DK)
			_disc(_st_wood, fx, fz, 0.95, 0.46, 12, BANNER_COLORS[i % BANNER_COLORS.size()].lerp(Color(0.3, 0.6, 0.25), 0.5))
	for sx in [-1.0, 1.0]:
		var sp := Vector3(sx * 7.0, 0.0, plaza_radius + 1.5)
		_box(_st_stone, Transform3D(Basis(), sp + Vector3(0.0, 0.6, 0.0)), Vector3(1.6, 1.2, 1.6), STONE_DK)
		_box(_st_stone, Transform3D(Basis(), sp + Vector3(0.0, 2.4, 0.0)), Vector3(0.8, 2.4, 0.8), STONE)
		_cyl(_st_stone, sp.x, sp.z, 3.6, 0.4, 0.4, 10, STONE)
	for i in 4:
		var a2 := TAU * float(i) / 4.0 + PI * 0.25
		var bx := cos(a2) * (plaza_radius + 2.0)
		var bz := sin(a2) * (plaza_radius + 2.0)
		_box(_st_wood, Transform3D(Basis(), Vector3(bx, 3.0, bz)), Vector3(0.2, 6.0, 0.2), TIMBER)
		_banner(bx, 5.6, bz + 0.1, atan2(bx, bz))


func _build_market() -> void:
	var n := 7
	for i in n:
		var a := TAU * float(i) / float(n) + 0.35
		var x := cos(a) * (plaza_radius - 4.0)
		var z := sin(a) * (plaza_radius - 4.0)
		var col: Color = ROOF_COLORS[i % ROOF_COLORS.size()].lerp(WALL_COLORS[i % WALL_COLORS.size()], 0.4)
		_box(_st_wood, Transform3D(Basis(Vector3.UP, -a), Vector3(x, 0.5, z)), Vector3(2.6, 1.0, 1.4), Color(0.42, 0.30, 0.19))
		for sx in [-1.2, 1.2]:
			var px: float = x + cos(a + PI * 0.5) * sx
			var pz: float = z + sin(a + PI * 0.5) * sx
			_box(_st_wood, Transform3D(Basis(), Vector3(px, 1.4, pz)), Vector3(0.16, 2.8, 0.16), TIMBER)
		_box(_st_wood, Transform3D(Basis(Vector3.UP, -a), Vector3(x, 2.8, z)), Vector3(3.0, 0.12, 1.8), col)
		_colliders.append({"pos": Vector3(x, 0.5, z), "size": Vector3(2.6, 1.0, 1.4)})


func _build_lanterns() -> void:
	var half := road_width * 0.5 + 1.4
	var pos_list: Array[Vector3] = []
	var d := 13.0
	var t := 8.0
	while t < town_radius:
		pos_list.append(Vector3(half, 0.0, t))
		pos_list.append(Vector3(-half, 0.0, t))
		pos_list.append(Vector3(t, 0.0, half))
		pos_list.append(Vector3(t, 0.0, -half))
		pos_list.append(Vector3(half, 0.0, -t))
		pos_list.append(Vector3(-half, 0.0, -t))
		pos_list.append(Vector3(-t, 0.0, half))
		pos_list.append(Vector3(-t, 0.0, -half))
		t += d
	for p in pos_list:
		var gy := _height(p.x, p.z)
		_box(_st_wood, Transform3D(Basis(), Vector3(p.x, gy + 1.6, p.z)), Vector3(0.18, 3.2, 0.18), TIMBER)
		_box(_st_glow, Transform3D(Basis(), Vector3(p.x, gy + 3.3, p.z)), Vector3(0.36, 0.4, 0.36), GLOW)
		_box(_st_wood, Transform3D(Basis(), Vector3(p.x, gy + 3.6, p.z)), Vector3(0.5, 0.12, 0.5), STONE_DK)


func _in_castle_zone(x: float, z: float) -> bool:
	return absf(x) < 30.0 and z < -40.0


func _build_houses() -> void:
	var placed: Array[Vector3] = []
	var step := 10.0
	var n := int(town_radius / step)
	var count := 0
	for ix in range(-n, n + 1):
		for iz in range(-n, n + 1):
			if count >= house_count:
				break
			var x := float(ix) * step
			var z := float(iz) * step
			var dist := sqrt(x * x + z * z)
			if dist < plaza_radius + 6.0 or dist > town_radius:
				continue
			if absf(x) < road_width * 0.5 + 5.0 or absf(z) < road_width * 0.5 + 5.0:
				continue
			if absf(dist - ring_radius) < road_width * 0.5 + 5.0:
				continue
			if _in_castle_zone(x, z):
				continue
			if absf(x - 54.0) < 17.0 and absf(z + 6.0) < 17.0:
				continue
			if absf(x + 52.0) < 17.0 and absf(z + 8.0) < 17.0:
				continue
			if absf(x - 6.0) < 11.0 and absf(z - 48.0) < 11.0:
				continue
			if _height(x, z) > 0.3:
				continue
			if _rng.randf() < 0.16:
				continue
			var px := x + _rng.randf_range(-1.6, 1.6)
			var pz := z + _rng.randf_range(-1.6, 1.6)
			var ok := true
			for q in placed:
				if Vector2(px - q.x, pz - q.z).length() < 9.0:
					ok = false
					break
			if not ok:
				continue
			placed.append(Vector3(px, 0.0, pz))
			_house_positions.append(Vector3(px, 0.0, pz))
			_house(Vector3(px, 0.0, pz))
			count += 1


func _house(pos: Vector3) -> void:
	var floors := 1
	var r := _rng.randf()
	if r < 0.28:
		floors = 3
	elif r < 0.66:
		floors = 2
	var w := _rng.randf_range(5.2, 7.6)
	var d := _rng.randf_range(5.2, 7.6)
	var fh := _rng.randf_range(2.7, 3.1)
	var wall: Color = WALL_COLORS[_rng.randi_range(0, WALL_COLORS.size() - 1)]
	var h := fh * floors
	var jetty := _rng.randf() < 0.6

	# каменный цоколь
	_stonewall(_st_stone, Transform3D(Basis(), pos + Vector3(0.0, 0.55, 0.0)), Vector3(w * 1.06, 1.1, d * 1.06), STONE_DK, 3)
	var y0 := 1.1
	for f in range(floors):
		var fw := w
		var fd := d
		if jetty and f > 0:
			fw = w * (1.0 + 0.06 * float(f))
			fd = d * (1.0 + 0.06 * float(f))
		var fy := y0 + fh * float(f)
		# корбельки под нависающим этажом
		if jetty and f > 0:
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_box(_st_wood, Transform3D(Basis(), pos + Vector3(sx * fw * 0.42, fy - 0.18, sz * fd * 0.42)), Vector3(0.3, 0.36, 0.3), TIMBER)
		# стена этажа
		_box(_st_wood, Transform3D(Basis(), pos + Vector3(0.0, fy + fh * 0.5, 0.0)), Vector3(fw, fh * 0.96, fd), wall)
		# фахверк на этаже
		_timber_frame(pos, fw, fd, fy, fy + fh * 0.96)
		# окна
		var wy := fy + fh * 0.55
		_window(pos, fd * 0.5, wy, 0.95, 1.15, true)
		_window(pos, -fd * 0.5, wy, 0.95, 1.15, true)
		_window_side(pos, fw * 0.5, wy, fd, 0.95, 1.15, true)
		_window_side(pos, -fw * 0.5, wy, fd, 0.95, 1.15, true)
		# балкон на верхнем жилом этаже
		if floors >= 2 and f == floors - 1 and _rng.randf() < 0.4:
			_balcony(pos, fd * 0.5, fy + 0.15, fw)
	# дверь
	_door(pos, d * 0.5, 1.1)
	# крыша
	var rh := _rng.randf_range(2.4, 3.6)
	var roof_col: Color = ROOF_COLORS[_rng.randi_range(0, ROOF_COLORS.size() - 1)]
	_box(_st_stone, Transform3D(Basis(), pos + Vector3(0.0, y0 + h + 0.10, 0.0)), Vector3(w * 1.14, 0.22, d * 1.14), STONE)
	_roof(_st_wood, Transform3D(Basis(), pos + Vector3(0.0, y0 + h + 0.22, 0.0)), Vector3(w * 1.16, rh, d * 1.16), _rng.randf() < 0.5, roof_col, 5)
	# эркер (слуховое окно)
	if _rng.randf() < 0.5:
		_dormer(pos, w, d, y0 + h + 0.2, rh, roof_col)
	# труба с оголовком
	if _rng.randf() < 0.85:
		var chx := pos.x + _rng.randf_range(-0.3, 0.3) * w
		var chz := pos.z - d * 0.2
		_box(_st_stone, Transform3D(Basis(), Vector3(chx, y0 + h + rh * 0.55, chz)), Vector3(0.7, 1.9, 0.7), STONE_DK)
		_box(_st_stone, Transform3D(Basis(), Vector3(chx, y0 + h + rh * 0.55 + 1.05, chz)), Vector3(0.95, 0.25, 0.95), STONE)
	_colliders.append({"pos": pos + Vector3(0.0, (y0 + h) * 0.5, 0.0), "size": Vector3(w, y0 + h, d)})


func _timber_frame(pos: Vector3, w: float, d: float, y0: float, y1: float) -> void:
	var h := y1 - y0
	# горизонтальные пояса
	_box(_st_wood, Transform3D(Basis(), pos + Vector3(0.0, y0 + 0.08, 0.0)), Vector3(w * 1.01, 0.16, d * 1.01), TIMBER)
	_box(_st_wood, Transform3D(Basis(), pos + Vector3(0.0, y1 - 0.08, 0.0)), Vector3(w * 1.01, 0.16, d * 1.01), TIMBER)
	# вертикальные стойки на фасадах ±Z и ±X
	var nz := maxi(2, int(w / 1.3))
	for i in range(nz + 1):
		var x := -w * 0.5 + w * float(i) / float(nz)
		for sz in [-1.0, 1.0]:
			_box(_st_wood, Transform3D(Basis(), pos + Vector3(x, y0 + h * 0.5, sz * d * 0.5)), Vector3(0.16, h, 0.16), TIMBER)
	var nx := maxi(2, int(d / 1.3))
	for i in range(nx + 1):
		var z := -d * 0.5 + d * float(i) / float(nx)
		for sx in [-1.0, 1.0]:
			_box(_st_wood, Transform3D(Basis(), pos + Vector3(sx * w * 0.5, y0 + h * 0.5, z)), Vector3(0.16, h, 0.16), TIMBER)
	# диагональные укосины на фасадах
	for sx in [-0.3, 0.3]:
		_box(_st_wood, Transform3D(Basis(Vector3.FORWARD, 0.62), pos + Vector3(sx * w, y0 + h * 0.5, d * 0.5 + 0.02)), Vector3(0.14, h * 1.05, 0.14), TIMBER)
		_box(_st_wood, Transform3D(Basis(Vector3.FORWARD, -0.62), pos + Vector3(sx * w, y0 + h * 0.5, -d * 0.5 - 0.02)), Vector3(0.14, h * 1.05, 0.14), TIMBER)


func _balcony(pos: Vector3, face_z: float, y: float, w: float) -> void:
	var z := pos.z + face_z + 0.7
	_box(_st_wood, Transform3D(Basis(), Vector3(pos.x, y, z)), Vector3(w * 0.8, 0.16, 1.4), TIMBER)
	var rail_y := y + 0.55
	_box(_st_wood, Transform3D(Basis(), Vector3(pos.x, rail_y, z + 0.65)), Vector3(w * 0.8, 0.12, 0.12), TIMBER)
	var n := maxi(2, int(w * 0.8 / 0.7))
	for i in range(n + 1):
		var bx := pos.x - w * 0.4 + (w * 0.8) * float(i) / float(n)
		_box(_st_wood, Transform3D(Basis(), Vector3(bx, rail_y - 0.28, z + 0.65)), Vector3(0.1, 0.56, 0.1), TIMBER)
	_colliders.append({"pos": Vector3(pos.x, y, z), "size": Vector3(w * 0.8, 0.3, 1.4)})


func _dormer(pos: Vector3, w: float, d: float, y: float, rh: float, roof_col: Color) -> void:
	var dx := pos.x + _rng.randf_range(-0.25, 0.25) * w
	var dz := pos.z + d * 0.32
	var dw := 1.4
	var dd := 1.2
	var dh := 1.3
	_box(_st_wood, Transform3D(Basis(), Vector3(dx, y + dh * 0.5, dz)), Vector3(dw, dh, dd), WALL_COLORS[0])
	_roof(_st_wood, Transform3D(Basis(Vector3.UP, 0.0), Vector3(dx, y + dh, dz)), Vector3(dw * 1.2, 0.8, dd * 1.2), true, roof_col, 3)
	_window(Vector3(dx, 0.0, dz - dd * 0.5), -dd * 0.5 - 0.0, y + dh * 0.55, 0.6, 0.7, false)


func _door(pos: Vector3, face_z: float, base_y: float) -> void:
	var z := pos.z + face_z + 0.03
	var frame := TIMBER.darkened(0.1)
	_box(_st_wood, Transform3D(Basis(), Vector3(pos.x, base_y + 1.1, z + 0.02)), Vector3(1.5, 2.4, 0.16), frame)
	_box(_st_wood, Transform3D(Basis(), Vector3(pos.x, base_y + 1.05, z + 0.12)), Vector3(1.15, 2.1, 0.1), Color(0.34, 0.23, 0.15))
	# доски
	for sx in [-0.3, 0.0, 0.3]:
		_box(_st_wood, Transform3D(Basis(), Vector3(pos.x + sx, base_y + 1.05, z + 0.18)), Vector3(0.06, 2.0, 0.02), TIMBER)
	_cyl(_st_wood, pos.x + 0.35, z + 0.18, base_y + 1.0, 0.07, 0.12, 6, Color(0.2, 0.15, 0.1))
	var awn := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-26.0)), pos + Vector3(0.0, base_y + 2.5, face_z + 0.5))
	_box(_st_wood, awn, Vector3(2.1, 0.12, 1.0), ROOF_COLORS[_rng.randi_range(0, ROOF_COLORS.size() - 1)])


func _window(pos: Vector3, face_z: float, y: float, ww: float, wh: float, with_shutters: bool) -> void:
	var s := signf(face_z)
	var zf := pos.z + face_z + s * 0.05
	# проём-свечение
	_quad(_st_glow, Vector3(pos.x - ww * 0.5, y - wh * 0.5, zf), Vector3(pos.x + ww * 0.5, y - wh * 0.5, zf), Vector3(pos.x + ww * 0.5, y + wh * 0.5, zf), Vector3(pos.x - ww * 0.5, y + wh * 0.5, zf), GLOW)
	# рама
	_box(_st_wood, Transform3D(Basis(), Vector3(pos.x, y, pos.z + face_z + s * 0.03)), Vector3(ww + 0.26, wh + 0.26, 0.06), TIMBER)
	# переплёт (крест)
	_box(_st_wood, Transform3D(Basis(), Vector3(pos.x, y, zf + s * 0.02)), Vector3(0.06, wh, 0.04), TIMBER)
	_box(_st_wood, Transform3D(Basis(), Vector3(pos.x, y, zf + s * 0.02)), Vector3(ww, 0.06, 0.04), TIMBER)
	# подоконник
	_box(_st_stone, Transform3D(Basis(), Vector3(pos.x, y - wh * 0.5 - 0.16, zf + s * 0.02)), Vector3(ww + 0.4, 0.1, 0.16), STONE)
	if with_shutters:
		for sx in [-1.0, 1.0]:
			_box(_st_wood, Transform3D(Basis(), Vector3(pos.x + sx * (ww * 0.5 + 0.16), y, zf - s * 0.02)), Vector3(0.22, wh + 0.1, 0.06), TIMBER.lerp(Color(0.6, 0.5, 0.4), 0.3))


func _window_side(pos: Vector3, face_x: float, y: float, d: float, ww: float, wh: float, with_shutters: bool) -> void:
	var s := signf(face_x)
	var xf := pos.x + face_x + s * 0.05
	_quad(_st_glow, Vector3(xf, y - wh * 0.5, pos.z - ww * 0.5), Vector3(xf, y - wh * 0.5, pos.z + ww * 0.5), Vector3(xf, y + wh * 0.5, pos.z + ww * 0.5), Vector3(xf, y + wh * 0.5, pos.z - ww * 0.5), GLOW)
	_box(_st_wood, Transform3D(Basis(), Vector3(pos.x + face_x + s * 0.03, y, pos.z)), Vector3(0.06, wh + 0.26, ww + 0.26), TIMBER)
	_box(_st_wood, Transform3D(Basis(), Vector3(xf + s * 0.02, y, pos.z)), Vector3(0.04, wh, 0.06), TIMBER)
	_box(_st_wood, Transform3D(Basis(), Vector3(xf + s * 0.02, y, pos.z)), Vector3(0.04, 0.06, ww), TIMBER)
	_box(_st_stone, Transform3D(Basis(), Vector3(xf + s * 0.02, y - wh * 0.5 - 0.16, pos.z)), Vector3(0.16, 0.1, ww + 0.4), STONE)
	if with_shutters:
		for sz in [-1.0, 1.0]:
			_box(_st_wood, Transform3D(Basis(), Vector3(xf - s * 0.02, y, pos.z + sz * (ww * 0.5 + 0.16))), Vector3(0.06, wh + 0.1, 0.22), TIMBER.lerp(Color(0.6, 0.5, 0.4), 0.3))


func _build_cathedral(pos: Vector3) -> void:
	var w := 16.0
	var d := 30.0
	var h := 12.0
	_stonewall(_st_stone, Transform3D(Basis(), pos + Vector3(0.0, h * 0.5, 0.0)), Vector3(w, h, d), STONE, 6)
	for sz in [-1.0, 1.0]:
		for sx in [-1.0, 1.0]:
			_stonewall(_st_stone, Transform3D(Basis(), pos + Vector3(sx * w * 0.55, h * 0.45, sz * d * 0.28)), Vector3(1.4, h * 0.9, 1.4), STONE_DK, 4)
	_roof(_st_wood, Transform3D(Basis(), pos + Vector3(0.0, h, 0.0)), Vector3(w * 1.1, 4.5, d * 1.02), false, Color(0.30, 0.30, 0.33), 6)
	var tx := pos.x
	var tz := pos.z + d * 0.5 + 2.0
	_stonewall(_st_stone, Transform3D(Basis(), Vector3(tx, 14.0, tz)), Vector3(7.0, 28.0, 7.0), STONE, 10)
	_cone(_st_wood, tx, tz, 28.0, 4.2, 9.0, 8, Color(0.28, 0.30, 0.40))
	var cols := [Color(0.9, 0.3, 0.3), Color(0.3, 0.6, 1.0), Color(1.0, 0.85, 0.3), Color(0.4, 0.9, 0.5)]
	for i in 4:
		var zz := pos.z - d * 0.3 + float(i) * (d * 0.2)
		for sx2 in [-1.0, 1.0]:
			var xf: float = pos.x + sx2 * (w * 0.5 + 0.06)
			_quad(_st_glow, Vector3(xf, 4.0, zz - 1.4), Vector3(xf, 4.0, zz + 1.4), Vector3(xf, 9.0, zz + 1.4), Vector3(xf, 9.0, zz - 1.4), cols[i])
	_disc_vertical(_st_glow, Vector3(tx, 20.0, tz + 3.56), 1.8, Color(1.0, 0.6, 0.25))
	_colliders.append({"pos": pos + Vector3(0.0, h * 0.5, 0.0), "size": Vector3(w, h, d)})
	_colliders.append({"pos": Vector3(tx, 14.0, tz), "size": Vector3(7.0, 28.0, 7.0)})


func _disc_vertical(st: SurfaceTool, c: Vector3, r: float, col: Color) -> void:
	var segs := 16
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		_tri(st, c, c + Vector3(cos(a1) * r, sin(a1) * r, 0.0), c + Vector3(cos(a0) * r, sin(a0) * r, 0.0), col)


func _build_guildhall(pos: Vector3) -> void:
	var w := 20.0
	var d := 14.0
	var h := 10.0
	_stonewall(_st_stone, Transform3D(Basis(), pos + Vector3(0.0, h * 0.5, 0.0)), Vector3(w, h, d), WALL_COLORS[3], 5)
	_roof(_st_wood, Transform3D(Basis(), pos + Vector3(0.0, h, 0.0)), Vector3(w * 1.08, 5.0, d * 1.08), true, ROOF_COLORS[0], 6)
	for sx in [-6.0, -2.0, 2.0, 6.0]:
		_cyl(_st_stone, pos.x + sx, pos.z + d * 0.5 + 1.2, 0.0, 0.6, h * 0.9, 12, STONE)
		_box(_st_stone, Transform3D(Basis(), Vector3(pos.x + sx, h * 0.9, pos.z + d * 0.5 + 1.2)), Vector3(1.4, 0.4, 1.4), STONE_DK)
	for i in 3:
		_box(_st_stone, Transform3D(Basis(), pos + Vector3(0.0, 0.12 + float(i) * 0.12, d * 0.5 + 2.4 - float(i) * 0.5)), Vector3(w * 0.8, 0.24, 1.2), STONE)
	for sx2 in [-7.0, -3.5, 3.5, 7.0]:
		_window(Vector3(pos.x + sx2, 0.0, pos.z), d * 0.5, 6.5, 1.2, 2.0, false)
	var label := Label3D.new()
	label.name = "GuildSign"
	label.text = "ГИЛЬДИЯ"
	label.font_size = 96
	label.pixel_size = 0.022
	label.modulate = Color(1.0, 0.85, 0.5)
	label.outline_size = 14
	label.outline_modulate = Color(0.12, 0.08, 0.04)
	add_child(label)
	label.position = pos + Vector3(0.0, h + 3.0, d * 0.5 + 1.2)
	_colliders.append({"pos": pos + Vector3(0.0, h * 0.5, 0.0), "size": Vector3(w, h, d)})


func _build_tavern(pos: Vector3) -> void:
	var w := 12.0
	var d := 10.0
	var h := 6.0
	_box(_st_wood, Transform3D(Basis(), pos + Vector3(0.0, h * 0.5, 0.0)), Vector3(w, h, d), WALL_COLORS[1])
	_timber_frame(pos, w, d, 0.0, h)
	_roof(_st_wood, Transform3D(Basis(), pos + Vector3(0.0, h, 0.0)), Vector3(w * 1.12, 3.4, d * 1.12), true, ROOF_COLORS[3], 5)
	for sx in [-4.0, 4.0]:
		_window(Vector3(pos.x + sx, 0.0, pos.z), d * 0.5, 3.4, 1.2, 1.4, true)
	_box(_st_wood, Transform3D(Basis(), pos + Vector3(0.0, h + 0.4, d * 0.5 + 0.1)), Vector3(3.4, 1.4, 0.2), Color(0.30, 0.20, 0.12))
	_colliders.append({"pos": pos + Vector3(0.0, h * 0.5, 0.0), "size": Vector3(w, h, d)})


func _build_castle() -> void:
	var base := CASTLE_HILL_H
	var cx := CASTLE_CENTER.x
	var cz := CASTLE_CENTER.y
	var bw := 30.0
	var bd := 22.0
	var wh := 6.0
	# куртины с зубцами и бойницами
	var walls := [
		[Vector3(cx, base, cz - bd * 0.5), Vector3(cx, base, cz + bd * 0.5)],
		[Vector3(cx - bw * 0.5, base, cz), Vector3(cx + bw * 0.5, base, cz)],
	]
	# четыре стороны: строим как курсы + зубцы
	_curtain(Vector3(cx, base, cz - bd * 0.5), Vector3(cx, base, cz + bd * 0.5), wh)
	_curtain(Vector3(cx, base, cz + bd * 0.5), Vector3(cx, base, cz - bd * 0.5), wh)
	_curtain(Vector3(cx - bw * 0.5, base, cz), Vector3(cx + bw * 0.5, base, cz), wh)
	_curtain(Vector3(cx + bw * 0.5, base, cz), Vector3(cx - bw * 0.5, base, cz), wh)
	# угловые башни с бойницами
	for sx in [-1.0, 1.0]:
		for sz2 in [-1.0, 1.0]:
			var tpos := Vector3(cx + sx * bw * 0.5, 0.0, cz + sz2 * bd * 0.5)
			_stonewall(_st_stone, Transform3D(Basis(), tpos + Vector3(0.0, base + 5.5, 0.0)), Vector3(5.2, 11.0, 5.2), STONE_DK, 8)
			_cone(_st_wood, tpos.x, tpos.z, base + 11.0, 3.4, 4.4, 12, Color(0.30, 0.28, 0.36))
			_banner(tpos.x, base + 7.0, tpos.z + 2.7, 0.0)
			# бойницы
			for k in 3:
				var yy := base + 3.0 + float(k) * 2.6
				_quad(_st_wood, Vector3(tpos.x - 0.12, yy - 0.5, tpos.z + 2.62), Vector3(tpos.x + 0.12, yy - 0.5, tpos.z + 2.62), Vector3(tpos.x + 0.12, yy + 0.5, tpos.z + 2.62), Vector3(tpos.x - 0.12, yy + 0.5, tpos.z + 2.62), Color(0.06, 0.06, 0.08))
			_colliders.append({"pos": tpos + Vector3(0.0, base + 5.5, 0.0), "size": Vector3(5.2, 11.0, 5.2)})
	# донжон: ярусы
	_stonewall(_st_stone, Transform3D(Basis(), Vector3(cx, base + 5.0, cz)), Vector3(9.0, 10.0, 9.0), STONE, 8)
	_stonewall(_st_stone, Transform3D(Basis(), Vector3(cx, base + 13.0, cz)), Vector3(7.6, 6.0, 7.6), STONE, 5)
	# машикули (выступы) под верхним ярусом
	for i in 8:
		var a := TAU * float(i) / 8.0
		_box(_st_stone, Transform3D(Basis(), Vector3(cx + cos(a) * 4.2, base + 9.7, cz + sin(a) * 4.2)), Vector3(0.7, 0.7, 0.7), STONE_DK)
	_cone(_st_wood, cx, cz, base + 16.0, 5.2, 8.0, 16, Color(0.26, 0.24, 0.32))
	_banner(cx, base + 24.0, cz + 0.1, 0.0)
	# окна донжона
	for i in 6:
		var a2 := TAU * float(i) / 6.0
		var xf2 := cx + cos(a2) * 4.52
		var zf2 := cz + sin(a2) * 4.52
		_quad(_st_glow, Vector3(xf2 - 0.5, base + 6.0, zf2 - 0.5), Vector3(xf2 + 0.5, base + 6.0, zf2 + 0.5), Vector3(xf2 + 0.5, base + 9.0, zf2 + 0.5), Vector3(xf2 - 0.5, base + 9.0, zf2 - 0.5), GLOW)
	_colliders.append({"pos": Vector3(cx, base + 10.0, cz), "size": Vector3(9.0, 20.0, 9.0)})
	# ворота замка (с юга)
	_box(_st_stone, Transform3D(Basis(), Vector3(cx, base + 2.2, cz + bd * 0.5)), Vector3(6.0, 4.4, 1.6), STONE_DK)
	_box(_st_wood, Transform3D(Basis(), Vector3(cx, base + 2.0, cz + bd * 0.5 + 0.9)), Vector3(4.2, 4.0, 0.3), Color(0.24, 0.16, 0.10))
	# подъёмная решётка (прутья)
	for k in 7:
		var gx := cx - 1.8 + float(k) * 0.6
		_box(_st_stone, Transform3D(Basis(), Vector3(gx, base + 2.0, cz + bd * 0.5 + 1.0)), Vector3(0.08, 4.0, 0.08), Color(0.3, 0.3, 0.32))


func _curtain(p0: Vector3, p1: Vector3, h: float) -> void:
	var dir := (p1 - p0)
	var L := dir.length()
	dir /= L
	var yaw := atan2(dir.x, dir.z)
	var mid := (p0 + p1) * 0.5
	_stonewall(_st_stone, Transform3D(Basis(Vector3.UP, yaw), mid + Vector3(0.0, h * 0.5, 0.0)), Vector3(1.6, h, L), STONE, 6)
	_merlons(_st_stone, p0 + Vector3(0.0, h, 0.0), p1 + Vector3(0.0, h, 0.0), 0.0, 0.9, 1.0, 0.8, 1.6, STONE_DK)
	_colliders.append({"pos": mid + Vector3(0.0, h * 0.5, 0.0), "size": Vector3(1.6, h, L)})


func _build_castle_stairs() -> void:
	var steps := 10
	var rise := CASTLE_HILL_H / float(steps)
	var run := 1.5
	var z0 := -40.0
	var halfw := 6.0
	for i in steps:
		var z := z0 - float(i) * run
		var top := rise * float(i + 1)
		var cy := top - rise * 0.5
		_box(_st_stone, Transform3D(Basis(), Vector3(0.0, cy, z)), Vector3(halfw * 2.0, rise, run * 1.02), STONE)
		_colliders.append({"pos": Vector3(0.0, cy, z), "size": Vector3(halfw * 2.0, rise, run)})
	for sx in [-1.0, 1.0]:
		for i in steps:
			var z := z0 - float(i) * run
			var top := rise * float(i + 1)
			_box(_st_stone, Transform3D(Basis(), Vector3(sx * (halfw + 0.4), top + 0.45, z)), Vector3(0.3, 0.9, 0.3), STONE_DK)
		_box(_st_stone, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-20.0)), Vector3(sx * (halfw + 0.4), CASTLE_HILL_H * 0.5 + 0.9, z0 - run * 4.5)), Vector3(0.3, 0.3, run * float(steps) * 1.05), STONE_DK)


## Озеленение: деревья, кусты и клумбы на газонах и вдоль улиц.
## Позиции проверяются на пересечение с домами, дорогами, площадью, замком.
func _build_greenery() -> void:
	# деревья по газонам (сетка + джиттер), подальше от дорог и домов
	var placed: Array[Vector3] = []
	var step := 8.0
	var n := int(town_radius / step)
	for ix in range(-n, n + 1):
		for iz in range(-n, n + 1):
			if placed.size() >= 46:
				break
			var x := float(ix) * step + _rng.randf_range(-2.0, 2.0)
			var z := float(iz) * step + _rng.randf_range(-2.0, 2.0)
			if not _spot_free(x, z, 3.0):
				continue
			placed.append(Vector3(x, 0.0, z))
			_tree(x, z)
	# кусты ближе к дорогам и у стен
	var bush := 0
	var t := 10.0
	while t < town_radius - 2.0 and bush < 40:
		for side in 4:
			var bx := 0.0
			var bz := 0.0
			match side:
				0: bx = road_width * 0.5 + 2.4; bz = t
				1: bx = -(road_width * 0.5 + 2.4); bz = t
				2: bx = t; bz = road_width * 0.5 + 2.4
				3: bx = t; bz = -(road_width * 0.5 + 2.4)
			if _spot_free(bx, bz, 1.6) and _rng.randf() < 0.6:
				_bush(bx, bz)
				bush += 1
		t += 9.0
	# клумбы на площади (внутри аркады)
	for i in 8:
		var a := TAU * float(i) / 8.0 + 0.39
		var fx := cos(a) * (plaza_radius - 7.0)
		var fz := sin(a) * (plaza_radius - 7.0)
		_flowerbed(fx, fz, 1.5)


func _spot_free(x: float, z: float, pad: float) -> bool:
	var r := Vector2(x, z).length()
	if r < plaza_radius + pad or r > town_radius - pad:
		return false
	if absf(x) < road_width * 0.5 + pad + 1.0 or absf(z) < road_width * 0.5 + pad + 1.0:
		return false
	if absf(r - ring_radius) < road_width * 0.5 + pad + 1.0:
		return false
	if _height(x, z) > 0.3:
		return false
	if absf(x - 54.0) < 16.0 and absf(z + 6.0) < 16.0:
		return false
	if absf(x + 52.0) < 16.0 and absf(z + 8.0) < 16.0:
		return false
	if absf(x - 6.0) < 10.0 and absf(z - 48.0) < 10.0:
		return false
	for hp in _house_positions:
		if Vector2(x - hp.x, z - hp.z).length() < 6.5 + pad:
			return false
	return true


func _tree(x: float, z: float) -> void:
	var gy := _height(x, z)
	var th := _rng.randf_range(3.2, 5.4)
	var r := _rng.randf_range(1.8, 2.8)
	var bark := Color(0.30, 0.22, 0.15).lerp(Color(0.4, 0.32, 0.22), _rng.randf())
	_cyl(_st_wood, x, z, gy, r * 0.16, th, 8, bark)
	var leaf := Color(0.16, 0.38, 0.16).lerp(Color(0.26, 0.46, 0.18), _rng.randf())
	_sphere(_st_leaf, x, gy + th + r * 0.5, z, r, 6, 10, leaf)
	_sphere(_st_leaf, x + r * 0.5, gy + th + r * 0.1, z + r * 0.3, r * 0.7, 5, 8, leaf.darkened(0.05))
	_sphere(_st_leaf, x - r * 0.5, gy + th + r * 0.2, z - r * 0.3, r * 0.65, 5, 8, leaf.lightened(0.04))


func _bush(x: float, z: float) -> void:
	var gy := _height(x, z)
	var r := _rng.randf_range(0.7, 1.2)
	var leaf := Color(0.14, 0.34, 0.15).lerp(Color(0.22, 0.42, 0.17), _rng.randf())
	_sphere(_st_leaf, x, gy + r * 0.7, z, r, 5, 8, leaf)


func _flowerbed(x: float, z: float, r: float) -> void:
	var gy := _height(x, z)
	_cyl(_st_stone, x, z, gy, r + 0.2, 0.35, 16, STONE_DK)
	_disc(_st_leaf, x, z, r, gy + 0.36, 16, Color(0.20, 0.40, 0.16))
	# цветы
	var flower_cols := [Color(0.9, 0.3, 0.35), Color(0.95, 0.8, 0.25), Color(0.8, 0.4, 0.85), Color(0.95, 0.95, 0.95)]
	for i in 10:
		var a := TAU * float(i) / 10.0 + _rng.randf() * 0.4
		var fr := _rng.randf_range(0.2, r - 0.3)
		var fx := x + cos(a) * fr
		var fz := z + sin(a) * fr
		var col: Color = flower_cols[i % flower_cols.size()]
		_cyl(_st_leaf, fx, fz, gy + 0.36, 0.05, 0.28, 5, Color(0.2, 0.4, 0.18), false)
		_sphere(_st_leaf, fx, gy + 0.68, fz, 0.13, 4, 6, col)


func _banner(x: float, y: float, z: float, yaw: float) -> void:
	var col: Color = BANNER_COLORS[_rng.randi_range(0, BANNER_COLORS.size() - 1)]
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))
	var p0 := xf * Vector3(-0.7, 0.0, 0.0)
	var p1 := xf * Vector3(0.7, 0.0, 0.0)
	var p2 := xf * Vector3(0.7, -2.2, 0.0)
	var p3 := xf * Vector3(-0.7, -2.2, 0.0)
	var tip := xf * Vector3(0.0, -3.0, 0.0)
	_quad(_st_wood, p0, p1, p2, p3, col)
	_tri(_st_wood, p3, p2, tip, col)


func _build_wall() -> void:
	var R := town_radius + 8.0
	var h := 5.0
	var t := 1.8
	var segs := 40
	var i := 0
	while i < segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p0 := Vector3(cos(a0) * R, 0.0, sin(a0) * R)
		var p1 := Vector3(cos(a1) * R, 0.0, sin(a1) * R)
		var mid := (p0 + p1) * 0.5
		var dir := p1 - p0
		var seg_len := dir.length() * 1.08
		var yaw := atan2(dir.x, dir.z)
		if absf(mid.x) < 6.0 and mid.z > 0.0:
			i += 1
			continue
		_stonewall(_st_stone, Transform3D(Basis(Vector3.UP, yaw), mid + Vector3(0.0, h * 0.5, 0.0)), Vector3(t, h, seg_len), STONE, 4)
		_merlons(_st_stone, Vector3(p0.x, h, p0.z), Vector3(p1.x, h, p1.z), 0.0, 0.8, 0.9, 0.7, t, STONE_DK)
		if i % 5 == 0:
			_stonewall(_st_stone, Transform3D(Basis(), mid + Vector3(0.0, (h + 4.0) * 0.5, 0.0)), Vector3(4.8, h + 4.0, 4.8), STONE_DK, 6)
			_cone(_st_wood, mid.x, mid.z, h + 4.0, 3.0, 3.5, 10, Color(0.30, 0.28, 0.36))
			_banner(mid.x + mid.normalized().x * 2.5, h + 2.0, mid.z + mid.normalized().y * 2.5, atan2(mid.x, mid.z))
			_colliders.append({"pos": mid + Vector3(0.0, (h + 4.0) * 0.5, 0.0), "size": Vector3(4.8, h + 4.0, 4.8)})
		else:
			_colliders.append({"pos": mid + Vector3(0.0, h * 0.5, 0.0), "size": Vector3(t, h, seg_len)})
		i += 1
	var gz := R - 1.0
	for sx in [-4.0, 4.0]:
		_stonewall(_st_stone, Transform3D(Basis(), Vector3(sx, 5.0, gz)), Vector3(3.0, 10.0, 3.0), STONE, 7)
		_cone(_st_wood, sx, gz, 10.0, 2.4, 3.0, 10, Color(0.30, 0.28, 0.36))
		_banner(sx, 8.0, gz + 1.6, 0.0)
		_colliders.append({"pos": Vector3(sx, 5.0, gz), "size": Vector3(3.0, 10.0, 3.0)})
	_stonewall(_st_stone, Transform3D(Basis(), Vector3(0.0, 9.0, gz)), Vector3(11.0, 2.0, 3.0), STONE_DK, 2)


func _commit() -> void:
	_commit_surface(_st_stone, "Stone", _mat_stone)
	_commit_surface(_st_wood, "Wood", _mat_wood)
	_commit_surface(_st_glow, "Glow", _mat_glow)
	_commit_surface(_st_water, "Water", _mat_water)
	_commit_surface(_st_paving, "Paving", _mat_paving)
	_commit_surface(_st_leaf, "Foliage", _mat_leaf)


func _commit_surface(st: SurfaceTool, surf_name: String, mat: Material) -> void:
	var mesh := st.commit()
	if mesh == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = surf_name
	mi.mesh = mesh
	mi.material_override = mat
	add_child(mi)


func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "TownCollision"
	for c in _colliders:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = c["size"]
		cs.shape = box
		cs.position = c["pos"]
		body.add_child(cs)
	add_child(body)
