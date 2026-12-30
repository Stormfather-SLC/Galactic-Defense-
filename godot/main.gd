extends Node3D

var player: Node3D
var camera: Camera3D
var enemies: Array[Dictionary] = []
var allies: Array[Dictionary] = []
var allied_kills := 0
const KINDS = ["Human","Kaiju","Winged Kaiju","Sentinel Cyborg","Blademaster Cyborg","Mech","Sea Kaiju","Ocean Mech","Air Mech"]
const SHORE = 1200.0
const EDGE = 64000.0
const CITY_NAMES = ["Haven", "Ironreach", "Ashfall", "Last Bastion"]
const CITY_POS = [Vector3(0,0,-100),Vector3(-30400,0,-28800),Vector3(0,0,30400),Vector3(-43200,0,36000)]
var city_index: int = 0
var exploration: bool = false
var travel_label: Label
var slots: Dictionary = {}
var slot_index: int = 1
var story_chapter: int = 0
var mentor_cursor: int = 0
var profession: String = "Untrained"
const PROFESSIONS = ["Pilot","Engineer","Medic","Scout","Researcher","Mechanic","Soldier","Miner","Navigator","Builder","Tactician","Biologist"]
const CHAPTERS = ["Ancient Signal","Earth Core","City Alliance","Genesis Evolution","Beyond Earth"]
var slot_button: Button
var dive_depth := 0.0
var water_mesh: MeshInstance3D
var world_environment: Environment
var world_sun: DirectionalLight3D
var world_sky: ShaderMaterial
var day_clock: float = 0.34
var local_lamps: Array[OmniLight3D] = []
var lighting_tick: float = 0.0
var daylight: float = 1.0
var weather_mode: int = 0
var weather_rain: GPUParticles3D
var weather_snow: GPUParticles3D
var weather_surface: ShaderMaterial
var wet_roads: Array[StandardMaterial3D] = []
var road_original_colors: Array[Color] = []
const CIVILIANS = 48
const ABILITIES = {"Human":["Field medkit","Field medkit","Field medkit"],"Sea Kaiju":["Tidal beam","Abyss lance","Storm surge"],"Winged Kaiju":["Sky shriek","Dive lance","Storm wing"],"Ocean Mech":["Torpedo salvo","Hull repair","Pulse cannon"],"Air Mech":["Sky barrage","Aero shield","Rail lance"],"Kaiju":["Venom fan","Frost lance","Inferno burst"],"Mech":["Siege cannon","Solar repair","Night barrage"],"Sentinel Cyborg":["Guardian pulse","Aegis pulse","Shadow pulse"],"Blademaster Cyborg":["Void slash","Crimson slash","Ion slash"]}
const AUDIO = {"strike":preload("res://audio/strike.wav"),"cannon":preload("res://audio/cannon.wav"),"breath":preload("res://audio/breath.wav"),"rifle":preload("res://audio/rifle.wav"),"crash":preload("res://audio/crash.wav"),"repair":preload("res://audio/repair.wav"),"wave":preload("res://audio/wave.wav")}
var sound_on := true
var active_sounds := 0
var guard_time := 0.0

func sound_fx(key: String, at: Vector3, volume: float = -8.0) -> void:
	if not sound_on or active_sounds >= 16: return
	var a := AudioStreamPlayer3D.new()
	a.stream = AUDIO[key]
	a.volume_db = volume
	a.unit_size = 12.0
	a.max_distance = 100.0
	add_child(a)
	a.global_position = at
	active_sounds += 1
	a.finished.connect(func():
		active_sounds -= 1
		a.queue_free())
	a.play()

func variant_detail(n: Node3D, kind: String, variant: int, c: Color) -> void:
	if kind == "Sea Kaiju":
		for side in [-1.0,1.0]:
			for j in range(6):
				ball(n,Vector3(side*0.55,3.0,-0.7-float(j)*0.22),Vector3(0.13,0.24,0.13),Color("ded6bd"))
		return
	if kind == "Winged Kaiju":
		for side in [-1.0,1.0]:
			for j in range(4):
				var claw := box_mesh(n,Vector3(side*0.55,1.0,-0.65-float(j)*0.28),Vector3(0.08,0.18,0.22),Color("e2d7b8"))
				claw.rotation.x = 0.35
			for j in range(5):
				box_mesh(n,Vector3(side*1.1,3.1,0.4+float(j)*0.65),Vector3(0.08,0.8-float(j)*0.08,0.16),c.lightened(0.38))
		return
	if is_kaiju(kind):
		for side in [-1.0,1.0]:
			for j in range(5):
				var plate := ball(n,Vector3(side*0.97,1.65+float(j)*0.42,0.22),Vector3(0.48,0.56,0.84),c.darkened(0.28))
				plate.rotation.z = side*0.3
			for j in range(4):
				box_mesh(n,Vector3(side*(0.18+float(j)*0.12),3.48,-1.65),Vector3(0.10,0.23,0.12),Color("eee4ca"))
			var horn := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.24
			cone.height = 0.65+variant*0.25
			horn.mesh = cone
			horn.material_override = material_for(c.lightened(0.6),variant == 2)
			n.add_child(horn)
			horn.position = Vector3(side*0.55,4.55,-0.35)
			horn.rotation.z = -side*0.5
		if variant == 1: n.scale = Vector3(0.88,1.12,0.92)
		elif variant == 2: n.scale = Vector3(1.18,1.02,1.15)
	elif is_mech(kind):
		for side in [-1.0,1.0]:
			for j in range(3):
				box_mesh(n,Vector3(side*0.76,2.15+float(j)*0.24,-0.83),Vector3(0.52,0.12,0.16),Color("111c27"))
			box_mesh(n,Vector3(side*1.65,4.12,0.0),Vector3(0.95,0.3,1.15),c.lightened(0.38))
			ball(n,Vector3(side*0.65,0.95,0.42),Vector3(0.56,0.56,0.56),Color("17232f"))
			if variant == 0:
				box_mesh(n,Vector3(side*1.0,4.15,0.2),Vector3(0.55,0.55,2.0),Color("27303b"))
			elif variant == 1:
				ball(n,Vector3(side*1.05,3.45,0.85),Vector3(0.75,0.75,0.65),Color("ffcc55"),true)
			else:
				for j in range(3):
					box_mesh(n,Vector3(side*1.5,3.75,float(j)*0.28-0.3),Vector3(0.65,0.35,0.18),Color("a87aff"),true)

var buildings: Array[Dictionary] = []
var mountains: Array[Dictionary] = []
var flight_altitude := 22.0
var rng := RandomNumberGenerator.new()
var health := 100.0
var max_health := 100.0
var energy := 100.0
var credits := 0
var job_seconds: float = 0.0
const UNLOCK_PRICES = {"Mech":500,"Ocean Mech":800,"Air Mech":1000,"Kaiju":1200,"Sea Kaiju":1500,"Winged Kaiju":1800,"Sentinel Cyborg":700,"Blademaster Cyborg":700}
var kills := 0
var wave := 1
var level := 0
var form_name := "Kaiju"
var attack_cd := 0.0
var power_cd := 0.0
var hit_cd := 0.0
var running := false
var hud: Label
var crosshair: Label
var notice: Label
var menu: PanelContainer
var menu_title: Label
var shield: Node3D
var shield_hp := 0.0
var fallen: Array[Node3D] = []
var notice_time := 0.0
var spawn_timer := 0.0
var first_person := false
var skin_index := 0
var humans: Array[Node3D] = []
var rescued := 0
var wall_segments: Array[Dictionary] = []
var ruins: Array[Node3D] = []
var skin_button: Button
var character_buttons: Array[Button] = []
var player_model: Node3D
var destroyed := 0
const SKINS = {
 "Human": ["5e655b","576372","7b6a5c"],
 "Sea Kaiju": ["3f6f76","434e66","66535f"],
 "Winged Kaiju": ["6f5e4a","56616f","765158"],
 "Ocean Mech": ["44535f","5d615f","3f4954"],
 "Kaiju": ["566451", "59606b", "70574a"],
 "Sentinel Cyborg": ["596f89", "8a8270", "5a636d"],
 "Blademaster Cyborg": ["6b637b", "7f5055", "4d7173"],
 "Mech": ["66727c", "80776a", "5a5f67"],
 "Air Mech": ["77818c","a4afb7","667385"]
}
const SKIN_NAMES = {
 "Human": ["Scout","Engineer","Ranger"],
 "Sea Kaiju": ["Leviathan","Abyss Drake","Storm Serpent"],
 "Winged Kaiju": ["Thunder Roc","Sky Terror","Ash Wyvern"],
 "Ocean Mech": ["Nautilus","Triton","Deep Sentinel"],
 "Kaiju": ["Forest Titan", "Frost Titan", "Magma Titan"],
 "Sentinel Cyborg": ["Guardian", "Gold Aegis", "Shadow Guard"],
 "Blademaster Cyborg": ["Void Blade", "Crimson Edge", "Ion Blade"],
 "Mech": ["Atlas Siege", "Solar Bastion", "Night Striker"],
 "Air Mech": ["Sky Titan", "Nimbus Lance", "Storm Raptor"]
}


const MODULES = ["Sentinel", "Blademaster", "Lifekeeper", "Sage Spawn", "Vanguard", "Stormcaller", "Pyromancer", "Cryoguard", "Earthshaper", "Lightbringer", "Shadow Stalker", "Pulse Runner", "Ironclad", "Thunder Knight", "Gravity Weaver", "Phase Walker", "Arc Engineer", "Ocean Warden", "Solar Knight", "Starforged"]
var fused: Array[int] = []
var module_cursor: int = 0
var fortress_fused: bool = false
var void_fused: bool = false

func module_cost(i: int) -> int:
	if i < 4: return 150 + i * 100
	return 500 + (i-4)*(i-4)*200

func fusion_name() -> String:
	if fortress_fused and void_fused: return "Ascended Void Sovereign"
	if void_fused: return "Void Sovereign"
	if fortress_fused: return "Fortress"
	if fused.size() == MODULES.size(): return "Chameleon"
	if fused.is_empty(): return "Unmodified"
	return " + ".join([MODULES[fused[0]], MODULES[fused[1]]]) if fused.size() == 2 else "%s (%d modules)" % [MODULES[fused[0]], fused.size()]

func fuse_module() -> void:
	if not form_name.contains("Cyborg"):
		say("Only cyborgs can fuse research modules.")
		return
	if fused.has(module_cursor):
		say("Already fused. Press T to choose another module.")
		return
	var price: int = module_cost(module_cursor)
	if credits < price:
		say("%s requires %d credits." % [MODULES[module_cursor], price])
		return
	credits -= price
	fused.append(module_cursor)
	max_health += 20.0 if module_cursor == 0 or module_cursor == 12 else 8.0
	health = minf(max_health, health+40.0)
	var chip := box_mesh(player_model,Vector3(0,2.5+float(fused.size()%5)*0.19,-0.87),Vector3(0.9,0.13,0.13),Color.from_hsv(float(module_cursor)/20.0,0.8,1.0),true)
	chip.rotation.z = float(module_cursor%3)*0.15
	say("Fusion unlocked: " + fusion_name(),4.0)
	sound_fx("repair",player.position)

func fuse_exclusive() -> void:
	if not form_name.contains("Cyborg"):
		say("Exclusive fusion requires a cyborg.")
		return
	if not fortress_fused:
		if credits < 2500:
			say("Fortress requires 2500 credits.")
			return
		credits -= 2500
		fortress_fused = true
		max_health += 180.0
		health = max_health
		for side in [-1.0,1.0]:
			box_mesh(player_model,Vector3(side*1.55,3.0,0),Vector3(1.0,1.2,1.3),Color("3e4b58"))
	elif not void_fused:
		if credits < 5000:
			say("Void Sovereign requires 5000 credits.")
			return
		credits -= 5000
		void_fused = true
		max_health += 120.0
		health = max_health
		ball(player_model,Vector3(0,3.0,-0.95),Vector3(0.8,0.8,0.35),Color("974bff"),true)
	else:
		say("Ascended Void Sovereign already unlocked.")
		return
	say("Exclusive fusion: " + fusion_name(),4.0)

func _ready() -> void:
	rng.randomize()
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = preload("res://art/sky_50.gdshader")
	world_sky = sky_mat
	sky.sky_material = sky_mat
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.background_color = Color("21344e")
	e.fog_enabled = true
	e.fog_light_color = Color("b8c4cf")
	e.fog_density = 0.0010
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_color = Color("dce3ea")
	e.ambient_light_energy = 0.40
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.ssao_enabled = true
	e.ssao_radius = 1.6
	e.ssao_intensity = 1.25
	e.ssr_enabled = true
	e.ssr_max_steps = 48
	e.ssil_enabled = true
	e.ssil_radius = 2.0
	e.glow_enabled = true
	e.glow_intensity = 0.12
	e.adjustment_enabled = true
	e.adjustment_contrast = 1.06
	e.adjustment_saturation = 0.94
	env.environment = e
	world_environment = e
	add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38, -48, 0)
	light.light_energy = 1.0
	light.light_color = Color("f4efe2")
	light.directional_shadow_max_distance = 420.0
	light.shadow_enabled = true
	light.light_angular_distance = 1.6
	add_child(light)
	world_sun = light
	build_world()
	update_daylight(0.0)
	camera = Camera3D.new()
	add_child(camera)
	camera.current = true
	camera.far = 12000
	camera.position = Vector3(0,38,65)
	camera.look_at(Vector3(0,2,-40))
	build_weather()
	make_ui()

var road_traffic: Array[Dictionary] = []

func build_world() -> void:
	build_wilderness()
	var ground := box_mesh(self, Vector3((SHORE-EDGE)*0.5,-0.55,0), Vector3(EDGE+SHORE,1,EDGE*2.0), Color("526b3d"))
	var terrain := ShaderMaterial.new()
	terrain.shader = preload("res://art/terrain_38.gdshader")
	terrain.set_shader_parameter("ground_tex", GROUND_TEX)
	terrain.set_shader_parameter("stone_tex", preload("res://art/stone_37.png"))
	terrain.set_shader_parameter("ground_normal", GROUND_NORMAL)
	ground.material_override = terrain
	weather_surface = terrain
	# Wider terrain, longer travel routes, and bigger spaces between cities in Version 1.2.
	for i in range(4):
		build_extra_city(i)
		build_headquarters(i)
		build_modern_streets(i)
		build_contemporary_districts(i)
		build_everyday_earth(i)
		build_modern_corridor(i)
		build_living_streets(i)
		build_night_lamps(i)

func add_wall(pos: Vector3, size: Vector3) -> void:
	var b := box_mesh(self,pos,size,Color("34475a"))
	wall_segments.append({"node":b,"pos":Vector2(pos.x,pos.z),"half":Vector2(size.x,size.z)*0.5,"hp":180.0,"hp_max":180.0,"height":size.y})
	box_mesh(b,Vector3(0,size.y*0.5,0),Vector3(size.x+0.3,0.7,size.z+0.3),Color("8594a5"))

func spawn_humans() -> void:
	for h in humans:
		if is_instance_valid(h): h.queue_free()
	humans.clear()
	for i in range(CIVILIANS):
		var h := Node3D.new()
		add_child(h)
		h.position = Vector3(rng.randf_range(-9,9),0,rng.randf_range(-45,32))
		build_human(h,[Color("505966"),Color("77736a"),Color("3f5147"),Color("857d72"),Color("3f4652"),Color("66564c")][i%6],false,i)
		prepare_rig(h,"Soldier")
		humans.append(h)

func update_humans(delta: float) -> void:
	for i in range(humans.size()-1,-1,-1):
		var h := humans[i]
		var target := Vector3(0,0,-78)
		var direction := (target-h.position).normalized()
		h.position += direction*delta*3.4
		animate_rig(h,delta,true,false)
		h.rotation.y = atan2(-direction.x,-direction.z)
		if h.position.z < -75:
			humans.remove_at(i)
			h.queue_free()
			rescued += 1
			if not is_kaiju(form_name): credits += 10

const ASPHALT_TEX = preload("res://art/asphalt.png")
const ASPHALT_NORMAL = preload("res://art/asphalt_normal.png")
const SKIN_TEX = preload("res://art/skin.png")
const SKIN_NORMAL = preload("res://art/skin_normal.png")
const METAL_TEX = preload("res://art/metal.png")
const METAL_NORMAL = preload("res://art/metal_normal.png")
const GROUND_TEX = preload("res://art/ground.png")
const GROUND_NORMAL = preload("res://art/ground_normal.png")
const CONCRETE_TEX = preload("res://art/concrete.png")
const CONCRETE_NORMAL = preload("res://art/concrete_normal.png")

func texture_surface(m: StandardMaterial3D, category: String) -> void:
	if m.emission_enabled: return
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.65
	m.normal_enabled = true
	m.normal_scale = 0.48
	match category:
		"asphalt":
			m.albedo_texture = ASPHALT_TEX
			m.normal_texture = ASPHALT_NORMAL
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.6
			m.roughness = 0.92
			wet_roads.append(m)
			road_original_colors.append(m.albedo_color)
		"skin":
			m.albedo_texture = preload("res://art/scales42.png")
			m.normal_texture = preload("res://art/scales42_normal.png")
			m.uv1_scale = Vector3.ONE * 1.8
			m.normal_scale = 0.62
			m.roughness = 0.82
			m.roughness_texture = preload("res://art/skin_rough40.png")
			m.metallic = 0.0
		"metal":
			m.albedo_texture = preload("res://art/alloy61.png")
			m.normal_texture = preload("res://art/alloy61_normal.png")
			m.metallic = 0.72
			m.roughness = 0.48
			m.roughness_texture = preload("res://art/metal_rough40.png")
		"ground":
			m.albedo_texture = GROUND_TEX
			m.normal_texture = GROUND_NORMAL
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.12
			m.roughness = 0.92
		"concrete":
			m.albedo_texture = preload("res://art/concrete61.png")
			m.normal_texture = preload("res://art/concrete61_normal.png")
			m.roughness = 0.88

func material_for(c: Color, glow: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.65 if not glow else 0.24
	m.metallic = 0.0
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	if not glow:
		m.normal_enabled = true
		m.normal_texture = preload("res://art/surface_micro52.png")
		m.normal_scale = 0.35
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 2.0
	if glow:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.45
	if c.get_luminance() < 0.25 and not glow:
		m.roughness = 0.68
	return m

const ARMOR_MESH = preload("res://art/armor60.obj")
const SERPENT_MESH = preload("res://art/serpent_skin.obj")
const WING_LEFT = preload("res://art/wing_left.obj")
const WING_RIGHT = preload("res://art/wing_right.obj")

func box_mesh(parent: Node3D, p: Vector3, s: Vector3, c: Color, glow: bool = false) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = s
	n.mesh = mesh
	if parent.has_meta("beveled_armor") and not glow and minf(s.x,minf(s.y,s.z)) > 0.12:
		n.mesh = ARMOR_MESH
		if s.y > s.x*1.7 and s.y > s.z*1.5:
			n.mesh = preload("res://art/forearm90.obj")
		n.scale = s
	if parent != self and not parent.has_meta("beveled_armor") and not glow and minf(s.x,minf(s.y,s.z)) >= 0.045 and maxf(s.x,maxf(s.y,s.z)) <= 2.0 and maxf(s.x,maxf(s.y,s.z)) < minf(s.x,minf(s.y,s.z))*8.0:
		n.mesh = preload("res://art/rounded91.obj")
		n.scale = s
	n.material_override = material_for(c,glow)
	if parent == self and s.y <= 0.25 and s.x > 5.0 and s.z > 5.0 and c.get_luminance() < 0.14 and not glow:
		texture_surface(n.material_override as StandardMaterial3D,"asphalt")
	parent.add_child(n)
	n.position = p
	if parent == self and s.length() < 350.0:
		n.visibility_range_end = 1400.0
	if minf(s.x,minf(s.y,s.z)) < 0.35: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func ball(parent: Node3D, p: Vector3, s: Vector3, c: Color, glow: bool = false) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 32
	mesh.rings = 20
	n.mesh = mesh
	n.material_override = material_for(c,glow)
	parent.add_child(n)
	n.position = p
	n.scale = s
	if parent == self and s.length() < 350.0: n.visibility_range_end = 1400.0
	if s.length() < 0.75: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func human_limb(parent: Node3D, a: Vector3, b: Vector3, r1: float, r2: float, tint: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = r2
	mesh.bottom_radius = r1
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 24
	part.mesh = mesh
	part.material_override = material_for(tint)
	parent.add_child(part)
	part.position = (a+b)*0.5
	part.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
	return part

func tailored_limb(parent: Node3D, a: Vector3, b: Vector3, radius: float, tint: Color) -> void:
	var part := MeshInstance3D.new()
	part.mesh = TAILORED_LIMB
	part.material_override = material_for(tint)
	parent.add_child(part)
	part.position = (a+b)*0.5
	part.scale = Vector3(radius,a.distance_to(b),radius)
	part.quaternion = Quaternion(Vector3.UP,(b-a).normalized())
	var mat := part.material_override as StandardMaterial3D
	mat.albedo_texture = preload("res://art/cloth61.png")
	mat.normal_enabled = true
	mat.normal_texture = preload("res://art/cloth61_normal.png")
	mat.roughness = 0.89
	mat.normal_scale = 0.35

const TAILORED_LIMB = preload("res://art/tailored_limb.obj")
const FABRIC_TEX = preload("res://art/fabric_real.png")
const FABRIC_NORMAL = preload("res://art/fabric_normal.png")

const JACKET_MESH = preload("res://art/jacket70.obj")
const HEAD_MESH = preload("res://art/face_41.obj")
const MOUNTAIN_MESH = preload("res://art/mountain.obj")
const TITAN_TORSO = preload("res://art/titan60.obj")

func sculpted_part(parent: Node3D, asset: Mesh, at: Vector3, dimensions: Vector3, tint: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = asset
	part.material_override = material_for(tint)
	parent.add_child(part)
	part.position = at
	part.scale = dimensions
	return part

func build_human(n: Node3D, outfit: Color, armored: bool, variant: int) -> void:
	var tones: Array[Color] = [Color("edbd97"),Color("c88f6a"),Color("976142"),Color("65432f"),Color("d4a17f"),Color("b47e53")]
	var skin: Color = tones[variant%tones.size()]
	var hair: Color = [Color("2c2520"),Color("181c23"),Color("5b4733"),Color("92724b")][variant%4]
	var jacket := outfit.darkened(0.12)
	var fabric := outfit.darkened(0.28)
	var boots := Color("262a2f") if armored else Color("404247")
	var glove := Color("30353c")
	var strap := Color("474d52")
	# Fine garment closure details on the front of the jacket.
	for stitch in range(5):
		box_mesh(n,Vector3(0,1.12+float(stitch)*0.042,-0.128),Vector3(0.012,0.009,0.006),strap)
	# More realistic human-scale anatomy.
	sculpted_part(n,JACKET_MESH,Vector3(0,1.26,0),Vector3(0.44,0.49,0.25),jacket)
	sculpted_part(n,preload("res://art/human_pelvis80.obj"),Vector3(0,0.95,0.0),Vector3(0.31,0.30,0.22),fabric)
	box_mesh(n,Vector3(0,1.02,-0.06),Vector3(0.26,0.07,0.09),strap)
	if not armored:
		box_mesh(n,Vector3(0,1.34,-0.12),Vector3(0.12,0.055,0.018),jacket.lightened(0.15))
	if armored:
		box_mesh(n,Vector3(0,1.27,-0.11),Vector3(0.34,0.40,0.14),Color("525d68"))
		box_mesh(n,Vector3(0,1.27,-0.175),Vector3(0.08,0.22,0.02),Color("79c4da"),true)
		box_mesh(n,Vector3(0,1.02,0.13),Vector3(0.22,0.16,0.11),Color("475159"))
	else:
		ball(n,Vector3(0,1.16,0.14),Vector3(0.24,0.31,0.11),Color("3e4542"))
		box_mesh(n,Vector3(0,1.03,0.13),Vector3(0.10,0.25,0.04),strap)
	human_limb(n,Vector3(0,1.44,-0.01),Vector3(0,1.58,0),0.065,0.058,skin)
	sculpted_part(n,HEAD_MESH,Vector3(0,1.665,0),Vector3(0.205,0.255,0.215),skin)
	box_mesh(n,Vector3(0,1.615,-0.103),Vector3(0.055,0.008,0.008),skin.darkened(0.32))
	for side in [-1.0,1.0]:
		ball(n,Vector3(side*0.103,1.655,0),Vector3(0.035,0.060,0.045),skin)
		ball(n,Vector3(side*0.044,1.684,-0.101),Vector3(0.036,0.017,0.010),skin.darkened(0.25))
		ball(n,Vector3(side*0.044,1.684,-0.106),Vector3(0.028,0.011,0.008),Color("c9c5bc"))
		var iris := ball(n,Vector3(side*0.044,1.684,-0.111),Vector3(0.010,0.010,0.005),Color("454b40"))
		(iris.material_override as StandardMaterial3D).roughness = 0.22
		box_mesh(n,Vector3(side*0.044,1.706,-0.101),Vector3(0.036,0.008,0.010),hair)
		var x: float = side*0.128
		tailored_limb(n,Vector3(x,0.91,0),Vector3(x,0.48,-0.015),0.084,fabric)
		ball(n,Vector3(x,0.47,-0.015),Vector3(0.13,0.14,0.14),fabric)
		var trouser := sculpted_part(n,preload("res://art/shin94.obj"),Vector3(x,0.305,0.0025),Vector3(0.135,0.35,0.14),fabric)
		trouser.rotation.x = -0.10
		sculpted_part(n,preload("res://art/boot_41.obj"),Vector3(x,0.08,-0.055),Vector3(0.145,0.15,0.26),boots)
		box_mesh(n,Vector3(x,0.10,0.05),Vector3(0.06,0.12,0.15),boots)
		sculpted_part(n,preload("res://art/human_shoulder80.obj"),Vector3(side*0.23,1.38,0),Vector3(0.16,0.18,0.17),jacket)
		var upper_sleeve := sculpted_part(n,preload("res://art/sleeve94.obj"),Vector3(side*0.27,1.25,-0.005),Vector3(0.15,0.28,0.15),jacket)
		upper_sleeve.rotation.z = side*0.29
		sculpted_part(n,preload("res://art/forearm90.obj"),Vector3(side*0.33,1.025,-0.035),Vector3(0.112,0.205,0.11),glove if armored else skin)
		sculpted_part(n,preload("res://art/hand52_-1.obj") if side < 0 else preload("res://art/hand52_1.obj"),Vector3(side*0.35,0.875,-0.068),Vector3(0.082,0.15,0.06),glove if armored else skin)
		if armored:
			box_mesh(n,Vector3(side*0.23,1.38,-0.08),Vector3(0.10,0.14,0.08),Color("59646d"))
			box_mesh(n,Vector3(side*0.31,1.12,-0.07),Vector3(0.08,0.11,0.08),Color("4a555e"))
	if armored:
		sculpted_part(n,preload("res://art/helmet90.obj"),Vector3(0,1.745,0.008),Vector3(0.25,0.20,0.26),Color("39424a"))
		box_mesh(n,Vector3(0,1.69,-0.126),Vector3(0.18,0.042,0.028),Color("5c7482"))
		box_mesh(n,Vector3(0.33,1.05,-0.18),Vector3(0.07,0.11,0.42),Color("303740"))
		box_mesh(n,Vector3(0.43,1.03,-0.32),Vector3(0.02,0.02,0.24),Color("111619"))
	else:
		sculpted_part(n,preload("res://art/hair42.obj"),Vector3(0,1.67,0.015),Vector3(0.222,0.265,0.235),hair)
		box_mesh(n,Vector3(0,1.25,-0.123),Vector3(0.014,0.30,0.012),jacket.darkened(0.25))
		for side in [-1.0,1.0]:
			box_mesh(n,Vector3(side*0.16,1.24,-0.10),Vector3(0.025,0.18,0.02),strap)


	# Recessed jacket pockets and contrasting garment piping.
	for side in [-1.0,1.0]:
		if not armored:
			box_mesh(n,Vector3(side*0.115,1.16,-0.119),Vector3(0.075,0.009,0.012),jacket.darkened(0.35))
			box_mesh(n,Vector3(side*0.10,1.07,-0.106),Vector3(0.12,0.012,0.014),jacket.lightened(0.13))
	# Layered clothing collar and subdued facial details.
	for side in [-1.0,1.0]:
		human_limb(n,Vector3(side*0.055,1.46,-0.065),Vector3(side*0.105,1.36,-0.115),0.021,0.012,jacket.darkened(0.16))
		ball(n,Vector3(side*0.044,1.693,-0.111),Vector3(0.039,0.007,0.012),skin.darkened(0.16))
		ball(n,Vector3(side*0.044,1.675,-0.109),Vector3(0.038,0.006,0.012),skin)
		for fold in range(3):
			var crease := ball(n,Vector3(side*0.128,0.55+float(fold)*0.035,-0.064),Vector3(0.10,0.018,0.022),fabric.darkened(0.09))
			crease.rotation.z = side*0.24
	for part in n.get_children():
		if part is MeshInstance3D:
			var mat := part.material_override as StandardMaterial3D
			if mat != null and (mat.albedo_color == jacket or mat.albedo_color == fabric):
				mat.albedo_texture = preload("res://art/cloth61.png")
				mat.normal_enabled = true
				mat.normal_texture = preload("res://art/cloth61_normal.png")
				mat.normal_scale = 0.45
				mat.uv1_triplanar = true
				mat.uv1_scale = Vector3.ONE * 8.0
				mat.roughness = 0.95
	for side in [-1.0,1.0]:
		box_mesh(n,Vector3(side*0.13,0.67,-0.067),Vector3(0.10,0.14,0.035),fabric.darkened(0.10))
		box_mesh(n,Vector3(side*0.13,0.035,-0.055),Vector3(0.15,0.045,0.27),boots.darkened(0.22))
		for tread in range(4):
			box_mesh(n,Vector3(side*0.13,0.025,-0.15+float(tread)*0.06),Vector3(0.14,0.016,0.026),boots.darkened(0.35))
		box_mesh(n,Vector3(side*0.13,0.73,-0.09),Vector3(0.108,0.035,0.024),fabric.darkened(0.16))
	for side in [-1.0,1.0]:
		# Sculpted knee pads, sleeve cuffs and subtle boot lacing.
		if armored:
			sculpted_part(n,preload("res://art/armor60.obj"),Vector3(side*0.128,0.48,-0.08),Vector3(0.12,0.15,0.055),Color("474e53"))
		ball(n,Vector3(side*0.30,1.12,-0.01),Vector3(0.108,0.045,0.105),jacket.darkened(0.15))
		for lace in range(3):
			box_mesh(n,Vector3(side*0.128,0.138,-0.10+float(lace)*0.023),Vector3(0.073,0.006,0.009),boots.lightened(0.18))
	for part in n.get_children():
		if part is MeshInstance3D:
			var skin_mat := part.material_override as StandardMaterial3D
			if skin_mat != null and skin_mat.albedo_color == skin:
				skin_mat.roughness = 0.66
				skin_mat.metallic = 0.0
				skin_mat.normal_texture = preload("res://art/skin_micro52.png")
				skin_mat.normal_scale = 0.38
				skin_mat.uv1_scale = Vector3.ONE * 12.0
				skin_mat.normal_enabled = true
				skin_mat.uv1_triplanar = true
				skin_mat.subsurf_scatter_enabled = true
				skin_mat.subsurf_scatter_strength = 0.08

const TITAN_SKULL39 = preload("res://art/titan_skull39.obj")
const TITAN_LIMB39 = preload("res://art/limb60.obj")
const COMBAT_CHASSIS39 = preload("res://art/combat_chassis39.obj")
const COMBAT_HELMET39 = preload("res://art/combat_helmet39.obj")

func monster(kind: String, c: Color) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	if is_mech(kind) or kind.contains("Cyborg"):
		n.set_meta("beveled_armor",true)
	if kind == "Soldier" or kind == "Human":
		build_human(n,c,kind == "Soldier",rng.randi_range(0,11))
		if kind == "Human":
			sculpted_part(n,preload("res://art/pack70.obj"),Vector3(0,1.24,0.18),Vector3(0.32,0.40,0.20),Color("404742"))
			box_mesh(n,Vector3(0,1.22,0.27),Vector3(0.12,0.18,0.08),Color("23282d"))
			for side in [-1.0,1.0]:
				box_mesh(n,Vector3(side*0.13,1.25,-0.13),Vector3(0.030,0.30,0.024),Color("3a4338"))
		else:
			box_mesh(n,Vector3(0.42,1.03,-0.30),Vector3(0.03,0.03,0.30),Color("181d22"))
			box_mesh(n,Vector3(0.44,1.03,-0.47),Vector3(0.012,0.012,0.16),Color("232a2f"))
	elif kind == "Winged Kaiju":
		sculpted_part(n,TITAN_TORSO,Vector3(0,2.5,0.35),Vector3(2.0,2.35,1.8),c)
		sculpted_part(n,TITAN_SKULL39,Vector3(0,4.0,-0.8),Vector3(1.35,1.15,1.65),c)
		box_mesh(n,Vector3(0,3.4,1.8),Vector3(1.2,0.18,4.2),c.darkened(0.15))
		for side in [-1.0,1.0]:
			sculpted_part(n,TITAN_LIMB39,Vector3(side*0.95,0.95,0.1),Vector3(0.95,1.7,1.05),c.darkened(0.08))
			ball(n,Vector3(side*1.4,2.9,-0.15),Vector3(0.75,1.3,0.8),c)
			var membrane := MeshInstance3D.new()
			membrane.mesh = WING_LEFT if side < 0.0 else WING_RIGHT
			var membrane_mat := material_for(c.darkened(0.18))
			membrane_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			membrane.material_override = membrane_mat
			n.add_child(membrane)
			membrane.set_meta("wing_side",side)
			ball(n,Vector3(side*0.45,4.08,-1.25),Vector3(0.24,0.24,0.24),Color("b79a63"),true)
		var beak := sculpted_part(n,preload("res://art/beak94.obj"),Vector3(0,3.65,-2.0),Vector3(0.48,1.15,0.48),Color("8b7658"))
		beak.rotation.x = PI*0.5
		for i in range(4):
			box_mesh(n,Vector3(0,3.55-i*0.18,1.2+i*0.7),Vector3(0.45,0.85,0.35),c.lightened(0.3))
		n.scale = Vector3(1.14,1.14,1.14)
	elif kind == "Sea Kaiju":
		# Serpent-style aquatic kaiju with the head angled down for a hunting posture.
		var skin_mesh := MeshInstance3D.new()
		skin_mesh.mesh = SERPENT_MESH
		skin_mesh.material_override = material_for(c)
		n.add_child(skin_mesh)
		for i in range(12):
			var t := float(i)/12.0
			var spine := box_mesh(n,Vector3(0,2.95-t*0.65,0.5+t*15.8),Vector3(0.16,0.65*(1.0-t)+0.12,0.42),c.darkened(0.12))
			spine.rotation.x = 0.38
		sculpted_part(n,TITAN_SKULL39,Vector3(0,3.55,-0.18),Vector3(1.55,1.45,2.0),c)
		sculpted_part(n,preload("res://art/jaw70.obj"),Vector3(0,3.55,-1.65),Vector3(1.05,0.72,1.28),c.darkened(0.12))
		for x in [-0.52,0.52]:
			ball(n,Vector3(x,3.7,-1.3),Vector3(0.22,0.22,0.22),Color("8be8ff"),true)
			var fin := sculpted_part(n,preload("res://art/fin90.obj"),Vector3(x*1.55,2.1,0.6),Vector3(0.35,1.4,2.0),c.lightened(0.16))
			fin.rotation.z = x*0.95
		for x in [-1.0,1.0]:
			var whisker := box_mesh(n,Vector3(x*0.72,3.25,-2.2),Vector3(0.1,0.1,1.55),c.lightened(0.5),true)
			whisker.rotation.x = 0.55
			whisker.rotation.y = x*0.3
		var tail_fin := sculpted_part(n,preload("res://art/fin90.obj"),Vector3(0,2.1,16.8),Vector3(0.35,2.4,1.9),c.lightened(0.22))
		tail_fin.rotation.x = 0.35
		n.scale = Vector3(1.02,1.02,1.02)
	elif is_kaiju(kind) or kind == "Enemy":
		sculpted_part(n,TITAN_TORSO,Vector3(0,2.3,0.05),Vector3(2.45,3.25,1.85),c)
		sculpted_part(n,TITAN_SKULL39,Vector3(0,4.05,-0.42),Vector3(1.62,1.42,1.86),c)
		sculpted_part(n,preload("res://art/jaw70.obj"),Vector3(0,3.68,-1.24),Vector3(1.28,0.66,1.24),c.darkened(0.16))
		box_mesh(n,Vector3(0,2.4,1.0),Vector3(1.0,0.24,2.6),c.darkened(0.08))
		for x in [-1.0,1.0]:
			sculpted_part(n,TITAN_LIMB39,Vector3(x,0.9,0),Vector3(0.95,1.88,1.15),c)
			sculpted_part(n,preload("res://art/titan_foot80.obj"),Vector3(x,0.19,-0.32),Vector3(1.08,0.46,1.55),c.darkened(0.09))
			sculpted_part(n,TITAN_LIMB39,Vector3(x*1.48,2.48,-0.3),Vector3(0.78,1.76,0.88),c)
			ball(n,Vector3(x*0.46,4.15,-1.15),Vector3(0.28,0.24,0.25),Color("bda16d"),true)
			for j in range(3):
				box_mesh(n,Vector3(x*0.75,0.55+j*0.38,-1.12),Vector3(0.08,0.15,0.18),Color("d7d0c4"))
		var continuous_tail := sculpted_part(n,preload("res://art/tail90.obj"),Vector3(0,1.15,2.85),Vector3(1.25,4.4,1.05),c)
		continuous_tail.rotation.x = PI*0.55
		for i in range(5):
			var spike := sculpted_part(n,preload("res://art/titan_spine80.obj"),Vector3(0,3.05-i*0.42,0.75+i*0.62),Vector3(0.42,0.84,0.42),c.lightened(0.22))
			spike.rotation_degrees.x = 28
		for x in [-1.0,1.0]:
			var horn := sculpted_part(n,preload("res://art/claw70.obj"),Vector3(x*0.64,4.38,-1.05),Vector3(0.18,0.55,0.28),c.lightened(0.40))
			horn.rotation.z = x*0.22
			horn.rotation.x = -0.25
	else:
		sculpted_part(n,COMBAT_CHASSIS39,Vector3(0,2.5,0),Vector3(2.2,2.1,1.4),c)
		sculpted_part(n,COMBAT_HELMET39,Vector3(0,4,0),Vector3(1.25,1.0,1.1),c.lightened(0.2))
		box_mesh(n,Vector3(0,4,-0.58),Vector3(0.95,0.22,0.08),Color("52efff"),true)
		box_mesh(n,Vector3(0,2.65,-0.74),Vector3(0.7,0.7,0.1),Color("52efff"),true)
		for x in [-1.0,1.0]:
			sculpted_part(n,preload("res://art/greave70.obj"),Vector3(x*0.65,0.95,0),Vector3(0.8,1.9,0.85),c)
			sculpted_part(n,preload("res://art/mech_arm80.obj"),Vector3(x*1.5,2.5,0),Vector3(0.85,2.0,0.85),c)
			box_mesh(n,Vector3(x*1.5,3.45,0),Vector3(1.1,0.65,1.2),c.lightened(0.25))
		if kind == "Sentinel Cyborg":
			box_mesh(n,Vector3(-1.9,2.35,-0.5),Vector3(1.3,2.6,0.35),c.lightened(0.35))
			box_mesh(n,Vector3(-1.9,2.35,-0.72),Vector3(0.5,1.5,0.08),Color("53dfff"),true)
		elif kind == "Blademaster Cyborg":
			for x in [-1.7,1.7]:
				var blade := box_mesh(n,Vector3(x,1.7,-0.8),Vector3(0.22,2.8,0.45),Color("c1ecff"),true)
				blade.rotation_degrees.x = -28
	if is_mech(kind):
		var steel := Color("283440")
		for x in [-1.0,1.0]:
			ball(n,Vector3(x*1.5,2.9,0),Vector3(0.95,0.95,0.95),steel)
			box_mesh(n,Vector3(x*0.65,1.2,-0.62),Vector3(0.9,1.1,0.32),c.lightened(0.18))
			box_mesh(n,Vector3(x*1.75,2.05,-1.85),Vector3(0.42,0.42,0.5),Color("ffb650"),true)
			box_mesh(n,Vector3(x*1.55,3.6,0),Vector3(1.5,1.05,1.8),steel)
			box_mesh(n,Vector3(x*1.75,2.05,-0.3),Vector3(1.0,1.4,1.3),steel)
			box_mesh(n,Vector3(x*1.75,2.05,-1.05),Vector3(0.55,0.55,1.6),Color("101b24"))
			box_mesh(n,Vector3(x*0.65,0.24,-0.25),Vector3(1.15,0.48,1.65),steel)
			box_mesh(n,Vector3(x*0.7,1.15,-0.5),Vector3(0.66,0.75,0.23),c.lightened(0.3))
			box_mesh(n,Vector3(x*0.75,2.75,0.95),Vector3(0.7,1.7,0.7),steel)
			box_mesh(n,Vector3(x*0.75,2.0,1.0),Vector3(0.35,0.3,0.4),Color("ff963d"),true)
		box_mesh(n,Vector3(0,3.0,-0.82),Vector3(1.4,0.6,0.25),steel)
		box_mesh(n,Vector3(0,3.0,-0.98),Vector3(0.8,0.15,0.08),Color("ffb650"),true)
		n.scale = Vector3.ONE*1.35
		for side in [-1.0,1.0]:
			for j in range(4):
				var plate := box_mesh(n,Vector3(side*1.6,2.2+float(j)*0.24,-0.76),Vector3(0.95,0.18,0.34),c.lightened(0.12))
				plate.rotation.z = side*0.16
				var metal := plate.material_override as StandardMaterial3D
				metal.metallic = 0.75
				metal.roughness = 0.32
			for j in range(3):
				ball(n,Vector3(side*0.9,2.65+float(j)*0.28,-0.83),Vector3(0.13,0.13,0.13),Color("b9c5d0"))
			var piston := box_mesh(n,Vector3(side*0.96,1.05,0.36),Vector3(0.18,1.25,0.18),Color("aab8c2"))
			piston.rotation.z = side*0.12
		# Extra mech detail for a more realistic silhouette.
		for side in [-1.0,1.0]:
			box_mesh(n,Vector3(side*0.95,3.35,-0.95),Vector3(0.28,0.28,1.15),Color("202b34"))
			box_mesh(n,Vector3(side*0.55,1.95,0.72),Vector3(0.28,1.05,0.28),Color("1a2430"))
			box_mesh(n,Vector3(side*1.18,3.95,-0.3),Vector3(0.34,0.18,1.55),Color("3a4854"))
			box_mesh(n,Vector3(side*1.45,2.2,1.05),Vector3(0.32,0.82,0.52),Color("3d4752"))
			ball(n,Vector3(side*0.55,1.45,0.76),Vector3(0.22,0.22,0.22),Color("a6b6c8"),true)
			ball(n,Vector3(side*1.45,2.15,-1.65),Vector3(0.18,0.18,0.18),Color("ffb650"),true)
		box_mesh(n,Vector3(0,4.55,0.18),Vector3(1.1,0.38,0.8),Color("d8e3ef"))
		box_mesh(n,Vector3(0,2.4,0.92),Vector3(1.22,0.22,0.55),Color("4d5966"))
		box_mesh(n,Vector3(0,2.72,-0.95),Vector3(0.88,0.12,0.12),Color("86dfff"),true)
		if kind == "Air Mech":
			for side in [-1.0,1.0]:
				var wing := box_mesh(n,Vector3(side*3.0,3.45,0.2),Vector3(3.4,0.18,1.4),Color("5a6c7d"))
				wing.rotation.z = side*0.25
				box_mesh(n,Vector3(side*2.2,2.8,1.1),Vector3(0.55,0.55,0.9),Color("7ee7ff"),true)
	elif kind == "Kaiju" or kind == "Enemy":
		for i in range(5):
			var spike := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.38
			cone.height = 1.4-float(i)*0.13
			spike.mesh = cone
			spike.material_override = material_for(c.lightened(0.45),true)
			n.add_child(spike)
			spike.position = Vector3(0,3.65-i*0.47,0.7+i*0.56)
			spike.rotation_degrees.x = 25
		for x in [-1.0,1.0]:
			for j in range(3):
				box_mesh(n,Vector3(x*1.5+float(j-1)*0.17,1.65,-0.72),Vector3(0.12,0.45,0.2),Color("e0d6b3"))
	elif kind.contains("Cyborg"):
		for x in [-1.0,1.0]:
			box_mesh(n,Vector3(x*0.65,1.15,-0.48),Vector3(0.55,0.85,0.25),c.darkened(0.4))
			box_mesh(n,Vector3(x*1.5,3.7,0),Vector3(1.15,0.32,1.3),c.darkened(0.4))
			box_mesh(n,Vector3(x*0.83,2.65,-0.75),Vector3(0.14,0.65,0.1),Color("58e8ff"),true)
	return n

var health_gauge: ProgressBar
var energy_gauge: ProgressBar

func make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	crosshair = Label.new()
	layer.add_child(crosshair)
	crosshair.text = "+"
	crosshair.add_theme_font_size_override("font_size",24)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -9
	crosshair.offset_top = -16
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.hide()
	hud = Label.new()
	layer.add_child(hud)
	var hud_back := Panel.new()
	layer.add_child(hud_back)
	layer.move_child(hud_back, hud.get_index())
	hud_back.position = Vector2(10,10)
	hud_back.size = Vector2(650,232)
	hud_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hud_style := StyleBoxFlat.new()
	hud_style.bg_color = Color(0.025,0.035,0.045,0.42)
	hud_style.set_corner_radius_all(8)
	hud_back.add_theme_stylebox_override("panel",hud_style)
	for i in range(2):
		var gauge := ProgressBar.new()
		layer.add_child(gauge)
		gauge.position = Vector2(20+i*305,216)
		gauge.size = Vector2(290,8)
		gauge.show_percentage = false
		gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("76bc91") if i == 0 else Color("7baecf")
		fill.set_corner_radius_all(3)
		gauge.add_theme_stylebox_override("fill",fill)
		if i == 0: health_gauge = gauge
		else: energy_gauge = gauge
	hud.position = Vector2(18,12)
	hud.add_theme_font_size_override("font_size",16)
	hud.add_theme_color_override("font_shadow_color",Color.BLACK)
	hud.add_theme_constant_override("shadow_offset_x",2)
	hud.add_theme_constant_override("shadow_offset_y",2)
	notice = Label.new()
	layer.add_child(notice)
	notice.position = Vector2(18,252)
	notice.add_theme_font_size_override("font_size",20)
	notice.modulate = Color("ffdb87")
	var controls := Label.new()
	layer.add_child(controls)
	controls.position = Vector2(18,645)
	controls.text = "WASD move | Shift sprint | Mouse aim | Space attack | Q power | E shield | R research\nV camera | C down | F up | M sound | B explore | N travel | K save | Y time | U weather | Esc menu"
	controls.add_theme_font_size_override("font_size",14)
	menu = PanelContainer.new()
	layer.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	menu.offset_left = -350
	menu.offset_right = 350
	menu.offset_top = -310
	menu.offset_bottom = 310
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.05,0.07,0.10,0.94)
	panel_style.border_color = Color("394650")
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	menu.add_theme_stylebox_override("panel",panel_style)
	var margin := MarginContainer.new()
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,24)
	menu.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",5)
	margin.add_child(column)
	menu_title = Label.new()
	menu_title.text = "KAIJU: GENESIS CORE\nVersion 9.4 — Organic Forms"
	menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_title.add_theme_font_size_override("font_size",28)
	column.add_child(menu_title)
	for kind in KINDS:
		var button := Button.new()
		button.text = "Play as " + kind + " — " + SKIN_NAMES[kind][skin_index]
		character_buttons.append(button)
		button.custom_minimum_size = Vector2(0,44)
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color("20282e")
		normal.set_corner_radius_all(6)
		button.add_theme_stylebox_override("normal",normal)
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color("35506a")
		button.add_theme_stylebox_override("hover",hover)
		column.add_child(button)
		button.pressed.connect(select_character.bind(kind))
	skin_button = Button.new()
	skin_button.text = "Skin set: 1 / 3 (click to cycle)"
	column.add_child(skin_button)
	skin_button.pressed.connect(cycle_skin)
	var tip := Label.new()
	tip.text = "Start as a human. Earn credits to unlock realistic combat forms."
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(tip)
	slot_button = Button.new()
	slot_button.text = "Character slot 1 / 10 (cycle)"
	column.add_child(slot_button)
	slot_button.pressed.connect(cycle_slot)
	refresh_unlock_menu()

func cycle_skin() -> void:
	skin_index = (skin_index+1)%3
	skin_button.text = "Skin set: %d / 3 (click to cycle)" % (skin_index+1)
	refresh_unlock_menu()

func refresh_unlock_menu() -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://origins_slots.cfg")
	var key := str(slot_index)
	var owned: Array = cfg.get_value(key,"owned",[])
	var money: int = int(cfg.get_value(key,"credits",0))
	for i in range(character_buttons.size()):
		var kind: String = KINDS[i]
		var price: int = int(UNLOCK_PRICES.get(kind,0))
		var unlocked: bool = kind == "Human" or owned.has(kind)
		character_buttons[i].text = ("Play: " if unlocked else "Unlock (%d credits): " % price) + kind + " — " + SKIN_NAMES[kind][skin_index]
		character_buttons[i].disabled = not unlocked and (not cfg.has_section(key) or money < price)
	menu_title.text = "KAIJU: GENESIS CORE — V9.4\nSlot %d | %d credits" % [slot_index,money]

func select_character(kind: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://origins_slots.cfg")
	var key := str(slot_index)
	var owned: Array = cfg.get_value(key,"owned",[])
	var money: int = int(cfg.get_value(key,"credits",0))
	if kind != "Human" and not owned.has(kind):
		var price: int = int(UNLOCK_PRICES.get(kind,0))
		if not cfg.has_section(key) or money < price: return
		owned.append(kind)
		cfg.set_value(key,"owned",owned)
		cfg.set_value(key,"credits",money-price)
		if cfg.save("user://origins_slots.cfg") != OK: return
	start_game(kind)

func start_game(kind: String) -> void:
	city_index = 0
	story_chapter = 0
	profession = "Untrained"
	exploration = false
	fused.clear()
	module_cursor = 0
	fortress_fused = false
	void_fused = false
	if is_instance_valid(player): player.queue_free()
	for enemy in enemies:
		if is_instance_valid(enemy.node): enemy.node.queue_free()
	for corpse in fallen:
		if is_instance_valid(corpse): corpse.queue_free()
	enemies.clear()
	for ally in allies:
		if is_instance_valid(ally.node): ally.node.queue_free()
	allies.clear()
	allied_kills = 0
	fallen.clear()
	shield = null
	shield_hp = 0
	form_name = kind
	job_seconds = 0.0
	if kind == "Human":
		max_health = 100.0
	elif kind == "Air Mech":
		max_health = 255.0
	elif kind == "Winged Kaiju":
		max_health = 274.0
	elif kind == "Mech" or kind == "Ocean Mech":
		max_health = 300.0
	elif kind == "Sentinel Cyborg":
		max_health = 150.0
	elif is_kaiju(kind):
		max_health = 302.0
	else:
		max_health = 95.0
	health = max_health
	energy = 100
	credits = 0
	kills = 0
	wave = 1
	level = 0
	attack_cd = 0
	power_cd = 0
	hit_cd = 0
	spawn_timer = 0
	# Restore only damaged or destroyed structures; preserve the authored facades.
	for b in buildings + wall_segments:
		if not is_instance_valid(b.node) or b.node.is_queued_for_deletion():
			var center: Vector2 = b.pos
			var half: Vector2 = b.half
			b.node = box_mesh(self,Vector3(center.x,b.height*0.5,center.y),Vector3(half.x*2,b.height,half.y*2),Color("536579"))
			if b.has("facade"): dress_tower(b.node,Vector3(half.x*2,b.height,half.y*2),int(b.facade))
		b.hp = b.hp_max
	for r in ruins:
		if is_instance_valid(r): r.queue_free()
	ruins.clear()
	destroyed = 0
	rescued = 0
	player = Node3D.new()
	add_child(player)
	player_model = monster(kind,Color(SKINS[kind][skin_index]))
	player_model.reparent(player,false)
	variant_detail(player_model,kind,skin_index,Color(SKINS[kind][skin_index]))
	guard_time = 0.0
	prepare_rig(player_model,kind)
	dive_depth = 0.0
	if is_mech(kind): player_model.scale = Vector3.ONE*1.35
	flight_altitude = 22.0 if kind == "Air Mech" or kind == "Winged Kaiju" else 0.0
	player.position = outside_spawn(kind, CITY_POS[city_index]+Vector3(0,26 if is_flying(kind) else 0,790))
	player.rotation.y = PI
	first_person = false
	camera_yaw = player.rotation.y
	camera_pitch = -0.12
	restore_slot(kind)
	if kind == "Human":
		exploration = true
		if profession == "Untrained": profession = "Scout"
	spawn_humans()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	update_camera(1.0)
	menu.hide()
	crosshair.show()
	running = true
	spawn_allies()
	spawn_wave()
	if kind == "Human":
		say("Move to earn Scout wages. ESC opens the unlock menu. B starts combat.",8.0)
		return
	say("Q: " + ABILITIES[kind][skin_index] + " | Two-front assault: watch land and sea!",4)
	sound_fx("wave",player.position)

func spawn_unit(kind: String, pos: Vector3, friendly: bool) -> Dictionary:
	var color := Color("4e9a79") if friendly else Color("b54c49")
	if is_mech(kind): color = Color("567eab") if friendly else Color("8d6b50")
	if kind == "Soldier": color = Color("536d49")
	var variant := rng.randi_range(0,2) if is_kaiju(kind) or is_mech(kind) else 0
	if is_kaiju(kind) or is_mech(kind): color = Color(SKINS[kind][variant])
	var n := monster(kind,color)
	variant_detail(n,kind,variant,color)
	prepare_rig(n,kind)
	n.position = outside_spawn(kind,pos)
	var hp := 245.0+wave*16.0 if kind == "Winged Kaiju" else 205.0+wave*15.0 if kind == "Air Mech" else 220.0+wave*18.0 if is_mech(kind) else 35.0+wave*3.0 if kind == "Soldier" else 222.0+wave*18.0
	var marker := Label3D.new()
	marker.text = ("ALLY " if friendly else "ENEMY ")+(SKIN_NAMES[kind][variant] if is_kaiju(kind) or is_mech(kind) else kind)
	marker.font_size = 32
	marker.pixel_size = 0.018
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.modulate = Color("85ffad") if friendly else Color("ff9585")
	n.add_child(marker)
	marker.position.y = 9.0 if kind == "Air Mech" else 8.4 if kind == "Winged Kaiju" else 7.0 if is_mech(kind) else 2.3 if kind == "Soldier" else 5.4
	return {"node":n,"hp":hp,"cd":rng.randf_range(0,1),"breath_cd":rng.randf_range(1,4),"kind":kind,"marker":marker,"variant":variant}

func spawn_allies() -> void:
	var count := 4 if is_kaiju(form_name) else 11
	if is_aquatic(form_name): count = 5
	for i in range(count):
		var kind := "Kaiju" if is_kaiju(form_name) else "Air Mech" if i == 0 else "Mech" if i < 3 else "Soldier"
		if form_name == "Winged Kaiju":
			kind = "Winged Kaiju" if i < 2 else "Kaiju"
		elif is_aquatic(form_name):
			kind = "Sea Kaiju" if is_kaiju(form_name) else "Ocean Mech"
		allies.append(spawn_unit(kind,player.position+Vector3(float(i-count/2.0)*10,0,-14-rng.randf_range(0,16)),true))

func spawn_wave() -> void:
	var cp: Vector3 = CITY_POS[city_index]
	var human_side: bool = not is_kaiju(form_name)
	var count: int = mini(6+wave,22)
	for i in range(count):
		var kind: String = "Kaiju" if human_side else "Mech"
		var pos: Vector3 = cp + Vector3(rng.randf_range(-165,165),0,rng.randf_range(860,970))
		if i%3 == 1:
			kind = "Sea Kaiju" if human_side else "Ocean Mech"
			pos = cp + Vector3(rng.randf_range(-80,80),0,rng.randf_range(860,970)) if cp.x < SHORE-2500 else Vector3(SHORE+rng.randf_range(22,180),-1,cp.z+rng.randf_range(-180,180))
		elif i%5 == 2 and human_side:
			kind = "Winged Kaiju"
			pos = cp + Vector3(rng.randf_range(-220,220),24,rng.randf_range(860,970))
		elif i%6 == 0 and not human_side:
			kind = "Air Mech"
			pos = cp + Vector3(rng.randf_range(-220,220),22,rng.randf_range(860,970))
		enemies.append(spawn_unit(kind,pos,false))
	if human_side and allies.size() < 14:
		allies.append(spawn_unit("Air Mech",cp+Vector3(0,18,760),true))
	if not human_side and allies.size() < 7:
		allies.append(spawn_unit("Winged Kaiju",cp+Vector3(0,22,760),true))
	if allies.size()<6:
		allies.append(spawn_unit("Sea Kaiju" if not human_side else "Ocean Mech",cp+Vector3(0,0,760),true))

func defeat_unit(unit: Dictionary, friendly: bool, player_credit: bool) -> void:
	var n: Node3D = unit.node
	unit.marker.queue_free()
	n.rotation_degrees.z = 90
	n.position.y = -2.0 if n.position.x >= SHORE else 1.0
	fallen.append(n)
	if friendly:
		allies.erase(unit)
	else:
		enemies.erase(unit)
		if player_credit:
			credits += 100 if is_mech(unit.kind) else 50 if is_kaiju(unit.kind) else 15
			kills += 1
			say(unit.kind+" defeated!")
		else:
			allied_kills += 1
			credits += 20
	if fallen.size() > 30:
		var old: Node3D = fallen.pop_front()
		old.queue_free()

func hurt_player(damage: float) -> void:
	if guard_time > 0: damage *= 0.45
	if fortress_fused: damage *= 0.65
	if fused.has(0): damage *= 0.85
	if shield_hp > 0:
		var absorbed := minf(shield_hp,damage)
		shield_hp -= absorbed
		damage -= absorbed
		if shield_hp <= 0 and is_instance_valid(shield):
			shield.queue_free()
			shield = null
			say("Shield destroyed!")
	health = maxf(0,health-damage)

# All models face local -Z. Attacks follow that direction, never behind the attacker.
func in_front(origin: Vector3, yaw: float, target: Vector3, reach: float, half_angle: float) -> bool:
	var offset := target-origin
	offset.y = 0
	if offset.length() > reach: return false
	if offset.length_squared() < 0.01: return true
	var forward := Vector3(-sin(yaw),0,-cos(yaw))
	return forward.dot(offset.normalized()) >= cos(half_angle)

func shot_effect(origin: Vector3, yaw: float, reach: float, color: Color, width: float, duration: float) -> void:
	var forward := Vector3(-sin(yaw),0,-cos(yaw))
	var beam := box_mesh(self,origin+forward*reach*0.5,Vector3(width,width,reach),color,true)
	beam.rotation.y = yaw
	if is_instance_valid(camera) and camera.global_position.distance_to(origin) < 65.0:
		var flash := OmniLight3D.new()
		flash.light_color = color
		flash.light_energy = 1.8
		flash.omni_range = clampf(width*8.0,2.0,12.0)
		add_child(flash)
		flash.position = origin
		get_tree().create_timer(minf(duration,0.12)).timeout.connect(flash.queue_free)
	get_tree().create_timer(duration).timeout.connect(beam.queue_free)

func breath_effect(origin: Vector3, yaw: float, reach: float, color: Color) -> void:
	shot_effect(origin,yaw,reach,color,0.7,0.32)
	for i in range(1,5):
		var forward := Vector3(-sin(yaw),0,-cos(yaw))
		var plume := ball(self,origin+forward*reach*float(i)/5.0,Vector3(0.65*i,0.45*i,reach/4.0),color,true)
		plume.rotation.y = yaw
		get_tree().create_timer(0.32).timeout.connect(plume.queue_free)

func fight_unit(unit: Dictionary, friendly: bool, delta: float) -> void:
	var n: Node3D = unit.node
	var target: Dictionary = {}
	var target_pos := player.position if not friendly else Vector3(0,0,20)
	var best: float = n.position.distance_to(target_pos) if not friendly else INF
	var candidates: Array[Dictionary] = enemies if friendly else allies
	for candidate in candidates:
		if candidate.hp <= 0: continue
		var d: float = n.position.distance_to(candidate.node.position)
		if not is_aquatic(unit.kind) and not is_flying(unit.kind) and candidate.node.position.x > SHORE+24.0: d += 500.0
		if d < best:
			best = d
			target = candidate
			target_pos = candidate.node.position
	if friendly and target.is_empty():
		animate_rig(n,delta,false,n.position.x>=SHORE)
		return
	var old_position := n.position
	var offset := target_pos-n.position
	offset.y = 0.0
	unit.cd = maxf(0,unit.cd-delta)
	unit.breath_cd = maxf(0,unit.breath_cd-delta)
	var reach := 15.0 if unit.kind == "Soldier" else 28.0 if unit.kind == "Air Mech" else 20.0 if is_mech(unit.kind) else 3.5
	var variant: int = unit.variant
	var breath_range := 18.0 if variant == 0 else 32.0 if variant == 1 else 23.0
	if unit.kind == "Sea Kaiju": breath_range = [34.0,45.0,28.0][variant]
	var breath: bool = is_kaiju(unit.kind) and unit.breath_cd <= 0 and offset.length() <= breath_range
	var mech_power: bool = is_mech(unit.kind) and unit.breath_cd <= 0 and offset.length() <= (36.0 if unit.kind == "Air Mech" else 24.0)
	if offset.length() > reach and not breath and not mech_power:
		var step := offset.normalized()*delta*(4.5 if unit.kind == "Soldier" else 3.4+minf(wave,8)*0.2)
		var p := move_clear(n.position+step,unit.kind)
		if p.x != INF: n.position = p
		else:
			p = move_clear(n.position+Vector3(-step.z,0,step.x),unit.kind)
			if p.x != INF: n.position = p
		offset = target_pos-n.position
		offset.y = 0.0
	if offset.length_squared() > 0.01:
		n.rotation.y = lerp_angle(n.rotation.y,atan2(-offset.x,-offset.z),minf(1,delta*9))
	animate_rig(n,delta,n.position.distance_to(old_position)>0.005,n.position.x>=SHORE)
	var attack_reach := breath_range if breath else 24.0 if mech_power else reach
	if unit.cd <= 0 and in_front(n.position,n.rotation.y,target_pos,attack_reach,0.25 if not is_kaiju(unit.kind) or breath else 0.8):
		unit.cd = 1.25 if unit.kind == "Soldier" else 1.6
		var damage := 3.0+wave*0.25 if unit.kind == "Soldier" else 22.0+wave*1.1 if is_mech(unit.kind) else 15.0+wave*0.8
		if breath:
			unit.breath_cd = 4.0 if variant == 0 else 6.0 if variant == 1 else 7.0
			damage = (25.0 if variant == 0 else 32.0 if variant == 1 else 45.0)+wave*1.3
			var colors := [Color("70f0a0"),Color("72cfff"),Color("ff652c")]
			if unit.kind == "Sea Kaiju": colors = [Color("42e7da"),Color("6179ff"),Color("d38aff")]
			show_special(special_style(unit.kind,variant),n.position+Vector3(0,3.7,0),(target_pos+Vector3(0,2.8,0)-n.position-Vector3(0,3.7,0)).normalized(),minf(breath_range,offset.length()+1),target_pos+Vector3(0,2,0),colors[variant])
			sound_fx("breath",n.position,-17.0)
		elif mech_power:
			unit.breath_cd = 7.0
			if variant == 1:
				unit.hp = minf(220.0+wave*18.0,unit.hp+35.0)
				sound_fx("repair",n.position,-17.0)
				return
			damage = (42.0 if unit.kind == "Air Mech" else (48.0 if variant == 0 else 36.0))+wave*1.2
			show_special(special_style(unit.kind,variant),n.position+Vector3(0,3,0),(target_pos+Vector3(0,2.8,0)-n.position-Vector3(0,3,0)).normalized(),offset.length(),target_pos+Vector3(0,2,0),Color("ffbe61") if variant == 0 else Color("a87aff"))
			sound_fx("cannon",n.position,-17.0)
		elif not is_kaiju(unit.kind):
			shot_effect(n.position+Vector3(0,1.3 if unit.kind == "Soldier" else 3.0,0),n.rotation.y,offset.length(),Color("7beeff") if friendly else Color("ff9b52"),0.07 if unit.kind == "Soldier" else 0.24,0.12)
		if not breath and not mech_power:
			sound_fx("rifle" if unit.kind == "Soldier" else "cannon" if is_mech(unit.kind) else "strike",n.position,-22.0)
		if target.is_empty(): hurt_player(damage)
		else: target.hp -= damage

func say(message: String, duration: float = 2.0) -> void:
	notice.text = message
	notice_time = duration

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode == KEY_ESCAPE:
		if running: save_slot()
		running = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		refresh_unlock_menu()
		crosshair.hide()
		menu.show()
		return
	if not running: return
	match event.keycode:
		KEY_B:
			exploration = not exploration
			say("Exploration mode" if exploration else "Battle resumed")
		KEY_N:
			travel_city()
		KEY_K:
			save_slot()
		KEY_J:
			visit_mentor()
		KEY_L:
			story_report()
		KEY_C:
			if is_flying(form_name):
				flight_altitude = maxf(0.0 if player.position.x < SHORE else 8.0, flight_altitude - 5.0)
			elif is_aquatic(form_name) and player.position.x >= SHORE:
				dive_depth = minf(14.0,dive_depth+4.0)
		KEY_F:
			if is_flying(form_name):
				flight_altitude = minf(300.0, flight_altitude + 5.0)
			else:
				dive_depth = maxf(0.0,dive_depth-4.0)
		KEY_U:
			weather_mode = (weather_mode+1)%3
			apply_weather()
		KEY_Y:
			day_clock = fposmod(day_clock+0.25,1.0)
			lighting_tick = 1.0
			update_daylight(0.0)
		KEY_SPACE: strike(false)
		KEY_Q: strike(true)
		KEY_E: grab_shield()
		KEY_R: research()
		KEY_T:
			module_cursor = (module_cursor+1)%MODULES.size()
			say("Module: %s | %d credits | G to fuse" % [MODULES[module_cursor], module_cost(module_cursor)],4.0)
		KEY_G: fuse_module()
		KEY_H: fuse_exclusive()
		KEY_M:
			sound_on = not sound_on
			say("Sound on" if sound_on else "Sound off")
		KEY_V:
			first_person = not first_person
			player_model.visible = not first_person
			if is_instance_valid(shield): shield.visible = not first_person

func research() -> void:
	if not form_name.contains("Cyborg"):
		say("Self-research is exclusive to cyborgs.")
		return
	var cost := 100 + level*75
	if credits < cost:
		say("Research requires %d credits." % cost)
		return
	credits -= cost
	level += 1
	max_health += 15
	health = minf(max_health,health+35)
	energy = 100
	say("Research level %d: stronger attacks and more health!" % level)

func grab_shield() -> void:
	if is_instance_valid(shield):
		shield.queue_free()
		shield = null
		shield_hp = 0
		say("Shield dropped.")
		return
	var closest: Node3D = null
	var dist := 5.0
	for corpse in fallen:
		if is_instance_valid(corpse):
			var d := corpse.position.distance_to(player.position)
			if d < dist:
				closest = corpse
				dist = d
	if closest == null:
		say("Move within 5 units of a fallen unit.")
		return
	fallen.erase(closest)
	closest.reparent(player)
	closest.position = Vector3(0,1.1,-2.1)
	closest.rotation_degrees = Vector3(0,0,90)
	closest.scale = Vector3.ONE*0.65
	shield = closest
	shield.visible = not first_person
	shield_hp = 50
	say("Fallen unit equipped as a shield!")

func strike(power: bool) -> void:
	if form_name == "Human" and power:
		if power_cd > 0 or energy < 30.0: return
		energy -= 30.0
		power_cd = 6.0
		health = minf(max_health,health+25.0)
		say("Field medkit: +25 health")
		return
	if power:
		if power_cd > 0 or energy < 30: return
		power_cd = 2.5
		energy -= 30
	else:
		if attack_cd > 0: return
		attack_cd = 0.45
	# Aim with the camera; character turns to face the attack in either view.
	player.rotation.y = camera_yaw
	var breath := is_kaiju(form_name) and power
	var reach := 30.0 if breath else (28.0 if power else 20.0) if is_mech(form_name) else (9.0 if power else 4.5)
	var damage := (48.0 if power else 24.0) + level*7.0
	damage += fused.size()*3.0
	if fused.has(1): damage *= 1.2
	if void_fused: damage *= 1.7
	if power and fused.has(2): health = minf(max_health,health+30.0)
	if power and fused.has(3): energy = minf(100.0,energy+15.0)
	if form_name == "Blademaster Cyborg": damage *= 1.25
	if is_mech(form_name): damage *= 1.45
	if form_name == "Sentinel Cyborg": damage *= 0.9
	if form_name == "Human":
		reach = 32.0
		damage = 6.0
	var half_angle := 0.12 if form_name == "Human" else 0.24 if breath else 0.18 if is_mech(form_name) else 0.85
	var style := "single" if form_name == "Human" else "beam" if breath or is_mech(form_name) else "melee"
	if power:
		style = special_style(form_name,skin_index)
	if power:
		say(ABILITIES[form_name][skin_index])
		if is_kaiju(form_name):
			reach = [18.0,38.0,25.0][skin_index]
			half_angle = [0.65,0.13,0.35][skin_index]
			damage *= [0.8,1.1,1.6][skin_index]
			power_cd = [2.0,3.0,4.0][skin_index]
		elif is_mech(form_name):
			if skin_index == 1:
				health = minf(max_health,health+65.0)
				guard_time = 4.0
				sound_fx("repair",player.position)
				say("Hull repair: health restored, armor boosted!" if form_name == "Ocean Mech" else "Solar repair: health restored, armor boosted!")
				return
			elif skin_index == 0:
				reach = 42.0
				damage *= 1.65
				power_cd = 4.0
			else:
				half_angle = 0.55
				damage *= 1.2
				power_cd = 2.0
	if power and void_fused:
		style = "area"
		reach = 30.0
	if power and style == "air": reach = maxf(reach,30.0)
	if power and form_name == "Sea Kaiju":
		reach = [34.0,45.0,28.0][skin_index]
		damage *= [1.05,1.2,1.15][skin_index]
		half_angle = [0.32,0.12,0.65][skin_index]
	if power and form_name == "Winged Kaiju":
		reach = [26.0,34.0,24.0][skin_index]
		damage *= [1.05,1.35,1.15][skin_index]
		half_angle = [0.55,0.15,0.75][skin_index]
	sound_fx("breath" if breath else "cannon" if is_mech(form_name) else "strike",player.position)
	var origin := player.position+Vector3(0,3.7 if is_kaiju(form_name) else 3.0 if is_mech(form_name) else 1.5,0)
	var aim := aim_direction() if (is_aquatic(form_name) and player.position.x >= SHORE) or is_flying(form_name) else Vector3(-sin(camera_yaw),0,-cos(camera_yaw))
	var color = Color(SKINS[form_name][skin_index]).lightened(0.45)
	var hits: Array[Dictionary] = []
	var center_hit := origin+aim*reach*0.65
	if style == "area":
		center_hit = player.position+aim*reach*0.45
	elif style == "air":
		center_hit = player.position+aim*reach*0.8
	for enemy in enemies:
		var target: Vector3 = enemy.node.position+Vector3(0,1.0 if enemy.kind == "Soldier" else 2.8,0)
		var offset := target-origin
		var valid := false
		if style == "area" or style == "air":
			valid = target.distance_to(center_hit) <= 9.0
		elif is_flying(form_name) or (is_aquatic(form_name) and player.position.x >= SHORE):
			valid = offset.length() <= reach and (offset.length()<0.1 or aim.dot(offset.normalized()) >= cos(half_angle))
		else:
			valid = in_front(player.position,player.rotation.y,enemy.node.position,reach,half_angle)
		if valid: hits.append(enemy)
	if style == "single":
		var nearest: Dictionary = {}
		var best := INF
		for enemy in hits:
			var d: float = player.position.distance_to(enemy.node.position)
			if d < best:
				best = d
				nearest = enemy
		hits.clear()
		if not nearest.is_empty(): hits.append(nearest)
		if not nearest.is_empty(): center_hit = nearest.node.position+Vector3(0,2,0)
		else: center_hit = origin+aim*minf(reach,8.0)
	show_special(style,origin,aim,reach,center_hit,color)
	for enemy in hits:
		enemy.hp -= damage
		if enemy.hp <= 0: defeat_unit(enemy,false,true)

	for b in buildings + wall_segments:
		if b.hp <= 0: continue
		var center: Vector2 = b.pos
		var half: Vector2 = b.half
		var pos2 := Vector2(player.position.x,player.position.z)
		var nearest := Vector2(clampf(pos2.x,center.x-half.x,center.x+half.x),clampf(pos2.y,center.y-half.y,center.y+half.y))
		if style == "single" and not hits.is_empty(): continue
		if (Vector3(nearest.x,0,nearest.y).distance_to(center_hit) <= 9.0 if style == "area" or style == "air" else in_front(player.position,player.rotation.y,Vector3(nearest.x,0,nearest.y),reach,half_angle)):
			b.hp -= damage
			if b.hp <= 0:
				b.node.queue_free()
				destroyed += 1
				sound_fx("crash",Vector3(center.x,0,center.y))
				for j in range(5):
					var rubble := box_mesh(self,Vector3(center.x+rng.randf_range(-half.x,half.x),0.35,center.y+rng.randf_range(-half.y,half.y)),Vector3(1.7,0.7,1.4),Color("777b80"))
					rubble.rotation.y = rng.randf_range(0,TAU)
					ruins.append(rubble)
				say("Structure destroyed!")

var camera_yaw := PI
var camera_pitch := -0.12

func _unhandled_input(event: InputEvent) -> void:
	if running and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		strike(false)
	if running and event is InputEventMouseMotion:
		camera_yaw -= event.relative.x * 0.003
		camera_pitch = clampf(camera_pitch-event.relative.y*0.003,-1.35,1.35)

func update_camera(_delta: float) -> void:
	var target_fov: float = 74.0 if first_person else 58.0 if form_name == "Human" else 68.0
	camera.fov = lerpf(camera.fov,target_fov,1.0-exp(-8.0*_delta))
	var forward := Vector3(-sin(camera_yaw)*cos(camera_pitch),sin(camera_pitch),-cos(camera_yaw)*cos(camera_pitch))
	var eye := player.position + Vector3(0,1.68 if form_name == "Human" else 8.2 if form_name == "Winged Kaiju" else 7.8 if is_flying(form_name) else 5.9 if is_mech(form_name) else 4.35,0)
	if first_person:
		camera.position = eye + Vector3(-sin(camera_yaw),0,-cos(camera_yaw))*0.65
		camera.look_at(camera.position+forward)
	else:
		var desired := eye-forward*(4.0 if form_name == "Human" else 26.0 if form_name == "Winged Kaiju" else 24.0 if is_flying(form_name) else 20.0 if form_name == "Sea Kaiju" else 11.5)+Vector3(0,0.8 if form_name == "Human" else 8.0 if form_name == "Winged Kaiju" else 7.5 if is_flying(form_name) else 5.0 if form_name == "Sea Kaiju" else 3.3,0)
		if form_name == "Human":
			desired += Vector3(cos(camera_yaw),0,-sin(camera_yaw))*0.38
		# Keep the camera outside structures by shortening the boom.
		var nearby: Array[Dictionary] = []
		for structure in buildings + wall_segments:
			var center: Vector2 = structure.pos
			if center.distance_squared_to(Vector2(eye.x,eye.z)) < 10000.0: nearby.append(structure)
		for j in range(1,13):
			var point := eye.lerp(desired,float(j)/12.0)
			var blocked := false
			for b in nearby:
				if b.hp <= 0: continue
				var c: Vector2 = b.pos
				var half: Vector2 = b.half
				if point.y < b.height+0.3 and absf(point.x-c.x)<half.x+0.3 and absf(point.z-c.y)<half.y+0.3:
					blocked = true
					break
			if blocked:
				desired = eye.lerp(desired,maxf(0.05,float(j-1)/12.0))
				break
		camera.position = desired
		camera.look_at(eye+forward*3.5)
	var submerged := camera.position.x >= SHORE and camera.position.y < -0.6
	world_environment.background_mode = Environment.BG_COLOR if submerged else Environment.BG_SKY
	world_environment.background_color = Color("123d52")
	world_environment.fog_light_color = Color("27677a") if submerged else Color("172333").lerp(Color("8698a9"),daylight)
	world_environment.fog_density = 0.025 if submerged else [0.00065,0.0022,0.0016][weather_mode]
	if is_instance_valid(weather_rain):
		weather_rain.position = camera.position+Vector3(0,13,0)
		weather_snow.position = camera.position+Vector3(0,10,0)
		weather_rain.emitting = weather_mode == 1 and not submerged
		weather_snow.emitting = weather_mode == 2 and not submerged

func move_clear(p: Vector3, kind: String) -> Vector3:
	p = domain_position(p,kind)
	for b in buildings + wall_segments:
		if b.hp <= 0: continue
		var center: Vector2 = b.pos
		var half: Vector2 = b.half
		if p.y < float(b.height)+1.0 and absf(p.x-center.x) < half.x+0.8 and absf(p.z-center.y) < half.y+0.8:
			return Vector3(INF,0,0)
	for m in mountains:
		if Vector2(p.x,p.z).distance_to(m.pos) < float(m.radius)*maxf(0.02,1.0-maxf(0.0,p.y)/float(m.height))+1.0 and p.y < float(m.height):
			return Vector3(INF,0,0)
	return p

func _process(delta: float) -> void:
	if not running: return
	update_road_traffic(delta)
	update_daylight(delta)
	guard_time = maxf(0,guard_time-delta)
	attack_cd = maxf(0,attack_cd-delta)
	power_cd = maxf(0,power_cd-delta)
	hit_cd = maxf(0,hit_cd-delta)
	energy = minf(100,energy+delta*(15.0 if fused.has(3) else 12.0))
	notice_time -= delta
	if notice_time <= 0: notice.text = ""
	var direction := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): direction.z -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): direction.z += 1
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): direction.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): direction.x += 1
	var old_player_position := player.position
	if direction.length_squared() > 0:
		if (is_aquatic(form_name) and player.position.x >= SHORE) or is_flying(form_name):
			var forward := aim_direction()
			var right := Vector3(cos(camera_yaw),0,-sin(camera_yaw))
			direction = (right*direction.x-forward*direction.z).normalized()
		else:
			direction = direction.normalized().rotated(Vector3.UP,camera_yaw)
		var speed := 4.5 if form_name == "Human" else 17.0 if form_name == "Blademaster Cyborg" else 15.0
		if player.position.x >= SHORE and is_aquatic(form_name): speed = 22.0
		if is_flying(form_name): speed = 42.0
		if exploration and form_name != "Human": speed *= 8.0
		if fused.has(11): speed *= 1.2
		if Input.is_physical_key_pressed(KEY_SHIFT): speed *= 1.65
		var p := move_clear(player.position+direction*speed*delta,form_name)
		if p.x != INF:
			player.position = p
			if is_flying(form_name): flight_altitude = clampf(flight_altitude+direction.y*speed*delta,0.0 if player.position.x < SHORE else 8.0,300.0)
			if p.x >= SHORE and is_aquatic(form_name):
				dive_depth = clampf(dive_depth-direction.y*speed*delta,0.0,14.0)
		player.rotation.y = lerp_angle(player.rotation.y,atan2(-direction.x,-direction.z),minf(1,delta*12))
	player.rotation.y = camera_yaw
	if is_flying(form_name):
		var flight_target: float = maxf(8.0,flight_altitude) if player.position.x >= SHORE else flight_altitude
		var vertical := move_clear(Vector3(player.position.x,move_toward(old_player_position.y,flight_target,delta*30.0),player.position.z),form_name)
		if vertical.x != INF: player.position = vertical
	elif player.position.x >= SHORE and is_aquatic(form_name):
		player.position.y = move_toward(old_player_position.y,-1.0-dive_depth,delta*6.0)
	else: dive_depth = 0.0
	animate_rig(player_model,delta,player.position.distance_to(old_player_position)>0.005,player.position.x>=SHORE)
	if form_name == "Human" and exploration and player.position.distance_to(old_player_position)>0.005:
		job_seconds += delta
		if job_seconds >= 5.0:
			job_seconds -= 5.0
			credits += 50
			say("%s shift: +50 credits" % profession)
	if not exploration:
		for ally in allies:
			if ally.hp > 0: fight_unit(ally,true,delta)
		for enemy in enemies:
			if enemy.hp > 0: fight_unit(enemy,false,delta)
	for i in range(allies.size()-1,-1,-1):
		if allies[i].hp <= 0: defeat_unit(allies[i],true,false)
	for i in range(enemies.size()-1,-1,-1):
		if enemies[i].hp <= 0: defeat_unit(enemies[i],false,false)
	if enemies.is_empty() and not exploration:
		spawn_timer += delta
		if spawn_timer >= 2.0:
			spawn_timer = 0
			wave += 1
			story_chapter = maxi(story_chapter, mini(4, int((wave-1)/3.0)))
			if allies.size() < 3:
				for j in range(3):
					var reinforcement := "Sea Kaiju" if form_name == "Sea Kaiju" else "Ocean Mech" if form_name == "Ocean Mech" else "Winged Kaiju" if form_name == "Winged Kaiju" and j == 0 else "Kaiju" if is_kaiju(form_name) else "Mech" if j == 0 else "Soldier"
					allies.append(spawn_unit(reinforcement,player.position+Vector3(float(j-1)*5,0,-12),true))
			health = minf(max_health,health+25)
			spawn_wave()
			sound_fx("wave",player.position)
			say("Wave %d! Land and sea attackers incoming." % wave)
	update_camera(delta)
	update_local_landscape()
	update_humans(delta)
	hud.text = "%s   |   Wave %d   |   Defeated %d\nHealth %d / %d   |   Energy %d   |   Shield %d\nCredits %d   |   Research %d   |   Enemies %d\n%s | %s | Evacuated %d/48 | Structures destroyed %d\nAllies %d | Allied defeats %d | Q: %s" % [form_name,wave,kills,health,max_health,energy,shield_hp,credits,level,enemies.size(),SKIN_NAMES[form_name][skin_index],"First person" if first_person else "Third person",rescued,destroyed,allies.size(),allied_kills,ABILITIES[form_name][skin_index]]
	hud.text += "\nTerrain: %s | Coast X=1200 | Position %.0f, %.0f" % ["Sky | Altitude %.0f" % player.position.y if is_flying(form_name) else "Ocean | Depth %.0f" % dive_depth if player.position.x>=SHORE else "Land",player.position.x,player.position.z]
	health_gauge.max_value = maxf(1.0,max_health)
	health_gauge.value = health
	energy_gauge.value = energy
	hud.text += "\nChapter: %s | Profession: %s | J mentor | L story" % [CHAPTERS[story_chapter],profession]
	hud.text += "\nNearest city: %s | %s | B: explore/battle | N: next city | K: save" % [nearest_city(), "EXPLORATION" if exploration else "BATTLE"]
	if form_name == "Human":
		hud.text += "\nScout work: walk in exploration mode | +50 credits per 5 seconds | ESC unlocks"
	if form_name.contains("Cyborg"):
		hud.text += "\nFusion: %s | %d/20 | T: %s (%d) | G fuse | H exclusive" % [fusion_name(),fused.size(),MODULES[module_cursor],module_cost(module_cursor)]
	if health <= 0:
		running = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		menu_title.text = "DEFEATED — Wave %d\n%d enemies defeated • Choose to respawn" % [wave,kills]
		crosshair.hide()
		save_slot()
		refresh_unlock_menu()
		menu.show()


func is_kaiju(kind: String) -> bool:
	return kind == "Kaiju" or kind == "Sea Kaiju" or kind == "Winged Kaiju"

func is_mech(kind: String) -> bool:
	return kind == "Mech" or kind == "Ocean Mech" or kind == "Air Mech"

func is_flying(kind: String) -> bool:
	return kind == "Air Mech" or kind == "Winged Kaiju"

func is_aquatic(kind: String) -> bool:
	return kind == "Sea Kaiju" or kind == "Ocean Mech"

func domain_position(p: Vector3, kind: String) -> Vector3:
	p.x = clampf(p.x,-EDGE,EDGE)
	p.z = clampf(p.z,-EDGE,EDGE)
	if is_flying(kind):
		p.y = clampf(p.y,0.0 if p.x < SHORE else 8.0,300.0)
		return p
	if not is_aquatic(kind):
		p.x = minf(SHORE-2.0,p.x)
	p.y = -1.0 if p.x >= SHORE else 0.0
	return p

func build_wilderness() -> void:
	# Ocean lies east of the fortified mainland. Surface is transparent for diving.
	box_mesh(self,Vector3((SHORE+EDGE)*0.5,-20,0),Vector3(EDGE-SHORE,2,EDGE*2.0),Color("254957"))
	water_mesh = box_mesh(self,Vector3((SHORE+EDGE)*0.5,-0.6,0),Vector3(EDGE-SHORE,0.12,EDGE*2.0),Color("247da6"))
	var water := StandardMaterial3D.new()
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(0.08,0.48,0.66,0.48)
	water.roughness = 0.22
	water.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ocean_material := ShaderMaterial.new()
	ocean_material.shader = preload("res://art/ocean.gdshader")
	water_mesh.material_override = ocean_material
	box_mesh(self,Vector3(SHORE-4,-0.015,0),Vector3(8,0.08,EDGE*2.0),Color("c9b38a"))
	for i in range(120):
		var x := rng.randf_range(SHORE+20,EDGE-200)
		var z := rng.randf_range(-EDGE+200,EDGE-200)
		ball(self,Vector3(x,-18,z),Vector3(8,5,12),Color("35625c"))
		# Surface foam is generated by the ocean shader instead of static blue bars.
	# Mountains are now a major explorable part of the world and block movement.
	mountains.clear()
	for i in range(140):
		var mountain := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 2.0
		cone.bottom_radius = rng.randf_range(28,72)
		cone.height = rng.randf_range(42,130)
		cone.radial_segments = 14
		mountain.mesh = MOUNTAIN_MESH
		mountain.scale = Vector3(cone.bottom_radius,cone.height,cone.bottom_radius)
		mountain.material_override = material_for(Color("697d79"))
		var rock_surface := mountain.material_override as StandardMaterial3D
		texture_surface(rock_surface,"concrete")
		rock_surface.albedo_texture = preload("res://art/rock73.png")
		rock_surface.normal_texture = preload("res://art/rock73_normal.png")
		rock_surface.uv1_world_triplanar = true
		rock_surface.uv1_scale = Vector3.ONE * 0.18
		rock_surface.albedo_color = Color("c1bbb0")
		add_child(mountain)
		var mx := rng.randf_range(-EDGE+200,-EDGE*0.7) if i < 60 else rng.randf_range(-EDGE*0.7,-500)
		var mz := rng.randf_range(-EDGE+200,EDGE-200)
		var near_city: bool = false
		for cp in CITY_POS:
			if Vector2(mx,mz).distance_to(Vector2(cp.x,cp.z)) < 900.0: near_city = true
		if near_city:
			mountain.queue_free()
			continue
		if absf(mx) < 120 and absf(mz) < 180: mz += 260
		mountain.position = Vector3(mx,cone.height*0.5,mz)
		mountains.append({"pos":Vector2(mx,mz),"radius":cone.bottom_radius,"height":cone.height})
	# Shared tree geometry keeps forest rendering relatively inexpensive.
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.28
	trunk_mesh.bottom_radius = 0.43
	trunk_mesh.height = 4.0
	trunk_mesh.radial_segments = 6
	var crown_mesh := CylinderMesh.new()
	crown_mesh.top_radius = 0.0
	crown_mesh.bottom_radius = 2.8
	crown_mesh.height = 7.0
	crown_mesh.radial_segments = 7
	var bark := material_for(Color("654832"))
	var leaves := material_for(Color("214e39"))
	for i in range(220):
		var x := rng.randf_range(-EDGE+200,-200) if i<750 else rng.randf_range(80,SHORE-30)
		var z := rng.randf_range(-EDGE+200,EDGE-200)
		if absf(z)<100 and x>0: continue
		if absf(x) < 90 and absf(z) < 220: continue
		var near_city: bool = false
		for cp in CITY_POS:
			if Vector2(x,z).distance_to(Vector2(cp.x,cp.z)) < 900.0: near_city = true
		if near_city: continue
		var trunk := MeshInstance3D.new()
		trunk.mesh = trunk_mesh
		trunk.material_override = bark
		add_child(trunk)
		trunk.position = Vector3(x,2,z)
		var crown := MeshInstance3D.new()
		crown.mesh = crown_mesh
		crown.material_override = leaves
		trunk.add_child(crown)
		crown.position.y = 4.0
		var top := MeshInstance3D.new()
		top.mesh = crown_mesh
		top.material_override = leaves
		trunk.add_child(top)
		top.position.y = 6.2
		top.scale = Vector3.ONE*0.72
	# Coastal kelp and sea stacks add a more realistic shoreline.
	for i in range(140):
		var base_x := rng.randf_range(SHORE + 18.0, SHORE + 420.0)
		var base_z := rng.randf_range(-4200,4200)
		for k in range(3):
			var kelp := box_mesh(self, Vector3(base_x + rng.randf_range(-3,3), -4.0 + float(k)*2.0, base_z + rng.randf_range(-2,2)), Vector3(0.22, 3.0, 0.22), Color("2f725c"))
			kelp.rotation.z = rng.randf_range(-0.18,0.18)
	for i in range(16):
		var stack := MeshInstance3D.new()
		var stone := CylinderMesh.new()
		stone.top_radius = rng.randf_range(2.5,5.5)
		stone.bottom_radius = stone.top_radius + rng.randf_range(1.0,3.5)
		stone.height = rng.randf_range(5.0,12.0)
		stone.radial_segments = 8
		stack.mesh = stone
		stack.material_override = material_for(Color("56646c"))
		add_child(stack)
		stack.position = Vector3(rng.randf_range(SHORE + 6.0, SHORE + 96.0), stone.height*0.5 - 1.2, rng.randf_range(-4200,4200))

func tech_plate(n: Node3D, at: Vector3, size: Vector3, tint: Color, tilt: float = 0.0) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 6
	mesh.top_radius = 0.36
	mesh.bottom_radius = 0.5
	mesh.height = 1.0
	part.mesh = mesh
	part.material_override = material_for(tint)
	n.add_child(part)
	part.position = at
	part.scale = size
	part.rotation.z = tilt
	return part

func future_detail(n: Node3D, kind: String) -> void:
	if is_mech(kind) or kind.contains("Cyborg"):
		var shell := Color("77848c")
		var accent := Color("5fa1b2") if kind != "Ocean Mech" else Color("4d9e8a")
		for side in [-1.0,1.0]:
			tech_plate(n,Vector3(side*1.55,3.75,0),Vector3(1.7,0.85,1.7),shell,side*0.23)
			tech_plate(n,Vector3(side*0.66,0.95,-0.3),Vector3(1.05,1.5,1.15),shell,side*0.08)
			tech_plate(n,Vector3(side*1.65,2.15,-0.15),Vector3(1.1,1.2,1.4),Color("233750"),side*0.12)
			box_mesh(n,Vector3(side*0.95,3.05,-0.78),Vector3(0.12,0.9,0.12),accent,true)
			if kind == "Air Mech":
				tech_plate(n,Vector3(side*2.5,3.3,0.7),Vector3(1.0,0.6,2.2),shell,side*0.4)
			elif kind == "Ocean Mech":
				tech_plate(n,Vector3(side*1.3,2.7,1.0),Vector3(0.85,1.35,1.65),Color("244d65"))
		ball(n,Vector3(0,2.85,-0.85),Vector3(0.75,0.75,0.28),accent,true)
	elif is_kaiju(kind):
		var glow := Color("a9fbff") if kind == "Sea Kaiju" else Color("ffc56c") if kind == "Winged Kaiju" else Color("9cff7c")
		for side in [-1.0,1.0]:
			for j in range(5):
				var z: float = 1.0+float(j)*2.4 if kind == "Sea Kaiju" else 0.25+float(j)*0.47
				var y: float = 2.6-float(j)*0.09 if kind == "Sea Kaiju" else 2.8-float(j)*0.16
				tech_plate(n,Vector3(side*0.75,y,z),Vector3(0.6,0.55,1.0),Color("25384c"),side*0.42)
				ball(n,Vector3(side*0.99,y,z),Vector3(0.13,0.25,0.62),glow,true)
			if kind == "Winged Kaiju":
				for j in range(4):
					var feather := tech_plate(n,Vector3(side*(2.5+float(j)*0.9),3.3,1.7+float(j)*0.36),Vector3(0.75,0.18,2.0),Color("344e77"),side*0.2)
					feather.rotation.y = side*0.25

func armor_shell(parent: Node3D, at: Vector3, size: Vector3, tint: Color, tilt: float = 0.0) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	# Use a solid tapered hull with UVs for the armor surface.
	part.mesh = preload("res://art/armor_hull_41.obj")
	part.scale = size
	part.material_override = material_for(tint)
	parent.add_child(part)
	part.position = at
	part.rotation.z = tilt
	return part

func creature_horn(parent: Node3D, a: Vector3, b: Vector3, radius: float, tint: Color) -> void:
	var horn := sculpted_part(parent,preload("res://art/horn_41.obj"),(a+b)*0.5,Vector3(radius*2.0,a.distance_to(b),radius*2.0),tint)
	horn.quaternion = Quaternion(Vector3.UP,(b-a).normalized())

func anatomical_detail(n: Node3D, kind: String) -> void:
	if is_mech(kind):
		var steel := Color("687783")
		var dark := Color("26323a")
		armor_shell(n,Vector3(0,3.0,-0.2),Vector3(2.38,1.6,1.65),steel)
		armor_shell(n,Vector3(0,4.03,-0.12),Vector3(1.42,0.82,1.25),dark)
		for side in [-1.0,1.0]:
			armor_shell(n,Vector3(side*1.55,3.64,0),Vector3(1.55,0.85,1.75),steel,side*0.23)
			armor_shell(n,Vector3(side*0.65,0.92,-0.18),Vector3(0.96,1.52,1.05),steel,side*0.06)
			human_limb(n,Vector3(side*0.95,0.45,0.42),Vector3(side*0.95,1.55,0.42),0.10,0.08,Color("a6b0b5"))
			human_limb(n,Vector3(side*1.75,2.03,-0.85),Vector3(side*1.75,2.03,-2.30),0.28,0.20,dark)
			for j in range(3):
				box_mesh(n,Vector3(side*1.05,2.8+float(j)*0.16,-0.78),Vector3(0.32,0.06,0.12),dark)
	elif kind == "Kaiju":
		var hide := Color("555c48")
		var bone := Color("b6aa8d")
		for side in [-1.0,1.0]:
			ball(n,Vector3(side*0.85,2.5,-0.27),Vector3(0.9,1.35,1.0),hide)
			ball(n,Vector3(side*0.95,1.3,0.18),Vector3(1.15,1.4,1.15),hide)
			for j in range(3):
				var x: float = side*1.0+float(j-1)*0.25
				creature_horn(n,Vector3(x,0.28,-0.45),Vector3(x,0.12,-0.94),0.13,bone)
				creature_horn(n,Vector3(side*1.5+float(j-1)*0.2,1.7,-0.45),Vector3(side*1.5+float(j-1)*0.2,1.35,-0.88),0.10,bone)
			creature_horn(n,Vector3(side*0.55,4.35,0.0),Vector3(side*0.9,4.9,0.65),0.25,hide)
	elif kind == "Sea Kaiju":
		for side in [-1.0,1.0]:
			for j in range(5):
				var z: float = -1.8+float(j)*0.22
				creature_horn(n,Vector3(side*0.45,3.42,z),Vector3(side*0.48,3.18,z-0.06),0.07,Color("c6b99f"))
	elif kind == "Winged Kaiju":
		for side in [-1.0,1.0]:
			for j in range(4):
				var x: float = side*(2.0+float(j)*1.25)
				human_limb(n,Vector3(x,3.35,0.6),Vector3(x+side*0.8,3.15,2.5+float(j)*0.25),0.10,0.025,Color("5b5046"))

func realism_geometry(n: Node3D, kind: String) -> void:
	if is_mech(kind) or kind.contains("Cyborg"):
		var alloy := Color("59636b")
		var graphite := Color("252b31")
		for side in [-1.0,1.0]:
			armor_shell(n,Vector3(side*0.64,2.75,-0.77),Vector3(0.94,1.18,0.58),alloy,side*0.17)
			human_limb(n,Vector3(side*0.91,0.45,0.45),Vector3(side*0.91,1.42,0.45),0.11,0.08,graphite)
			for j in range(3):
				box_mesh(n,Vector3(side*0.67,0.18,float(j)*0.33-0.5),Vector3(1.02,0.14,0.16),graphite)
			# Mechanical joint collars and recessed fasteners.
			for bolt in range(3):
				ball(n,Vector3(side*1.48,3.55+float(bolt)*0.13,-0.87),Vector3(0.09,0.09,0.045),Color("9aa2a5"))
			human_limb(n,Vector3(side*0.65,1.53,0.23),Vector3(side*0.65,1.71,0.23),0.32,0.32,graphite)
			if kind == "Ocean Mech" or kind == "Air Mech":
				human_limb(n,Vector3(side*1.05,3.0,0.8),Vector3(side*1.05,2.15,1.0),0.33,0.24,graphite)
	elif kind == "Kaiju":
		for side in [-1.0,1.0]:
			ball(n,Vector3(side*0.63,3.85,-0.86),Vector3(0.46,0.29,0.83),Color("414941"))
			for j in range(4):
				creature_horn(n,Vector3(side*0.42,3.64,-1.55+float(j)*0.18),Vector3(side*0.42,3.48,-1.58+float(j)*0.18),0.055,Color("c5bca4"))
	elif kind == "Sea Kaiju":
		for side in [-1.0,1.0]:
			for j in range(8):
				var z: float = 1.0+float(j)*1.65
				ball(n,Vector3(side*(0.87-float(j)*0.065),2.26,z),Vector3(0.26,0.45,0.74),Color("46595a"))
	elif kind == "Winged Kaiju":
		for side in [-1.0,1.0]:
			for j in range(4):
				var x: float = side*(2.5+float(j)*1.15)
				creature_horn(n,Vector3(x,3.45,1.2),Vector3(x+side*0.7,3.15,2.65),0.10,Color("55504a"))

func prepare_rig(n: Node3D, kind: String) -> void:
	realism_geometry(n,kind)
	future_detail(n,kind)
	anatomical_detail(n,kind)
	# Additional mechanical linkages and organic ridges, attached to the existing animation rig.
	if is_mech(kind) or kind.contains("Cyborg"):
		for side in [-1.0,1.0]:
			for link in range(2):
				var x: float = side*(0.78+float(link)*0.18)
				human_limb(n,Vector3(x,0.60,0.48),Vector3(x,1.43,0.55),0.075,0.052,Color("8c979e"))
			for vent in range(4):
				box_mesh(n,Vector3(side*0.67,3.04-float(vent)*0.095,-0.92),Vector3(0.34,0.038,0.075),Color("252a2d"))
	elif is_kaiju(kind):
		for side in [-1.0,1.0]:
			for ridge in range(4):
				var z: float = -0.38+float(ridge)*0.25
				var cheek := ball(n,Vector3(side*(0.60+float(ridge)*0.035),3.82,z),Vector3(0.22,0.23,0.39),Color("53594e"))
				cheek.rotation.x = -0.24
	# Mesh parts are moved under hip, shoulder and tail pivots.
	if is_aquatic(kind):
		var tint := Color("4b6564") if is_kaiju(kind) else Color("526d80")
		for side in [-1.0,1.0]:
			var fin := sculpted_part(n,preload("res://art/fin90.obj"),Vector3(side*1.65,2.1,0.6),Vector3(1.5,0.24,1.8),tint)
			fin.rotation.z = side*0.30
			if is_mech(kind):
				ball(n,Vector3(side*1.0,2.7,1.1),Vector3(0.8,0.8,1.7),Color("172b40"))
				ball(n,Vector3(side*1.0,2.7,1.9),Vector3(0.5,0.5,0.22),tint,true)
		if is_kaiju(kind):
			for j in range(4):
				ball(n,Vector3(0,0.8,3.1+j*0.55),Vector3(0.8-j*0.12,0.55,1.15),tint)
			box_mesh(n,Vector3(0,0.85,5.1),Vector3(2.2,0.22,0.65),tint)
	if is_mech(kind) or kind.contains("Cyborg"):
		for side in [-1.0,1.0]:
			human_limb(n,Vector3(side*0.80,0.65,0.44),Vector3(side*0.80,1.72,0.44),0.11,0.08,Color("89949c"))
			for vent in range(4):
				box_mesh(n,Vector3(side*0.72,2.73+float(vent)*0.15,0.79),Vector3(0.30,0.06,0.10),Color("242a2d"))
	if kind == "Human" or kind == "Soldier":
		for side in [-1.0,1.0]:
			box_mesh(n,Vector3(side*0.14,1.16,-0.121),Vector3(0.07,0.009,0.009),Color("454a47"))
	if is_mech(kind) or kind.contains("Cyborg"):
		for side in [-1.0,1.0]:
			for groove in range(3):
				var seam := box_mesh(n,Vector3(side*0.71,2.55+float(groove)*0.19,-1.01),Vector3(0.48,0.028,0.05),Color("252b30"))
				seam.rotation.z = side*0.17
			for bolt in range(2):
				ball(n,Vector3(side*0.66,0.85+float(bolt)*0.25,-0.72),Vector3(0.07,0.07,0.04),Color("a0a5a8"))
	elif kind == "Kaiju":
		for ridge in range(5):
			var y: float = 2.0+float(ridge)*0.30
			creature_horn(n,Vector3(0,y,0.79),Vector3(0,y+0.22,1.18),0.15,Color("5d6054"))
	var parts := n.get_children()
	var body := Node3D.new()
	n.add_child(body)
	var pivots: Array[Node3D] = []
	var hip := 0.85 if (kind == "Soldier" or kind == "Human") else 1.65
	var shoulder := 1.43 if (kind == "Soldier" or kind == "Human") else 3.3
	var spread := 0.128 if (kind == "Soldier" or kind == "Human") else 1.0 if is_kaiju(kind) else 0.65
	var arm_spread := 0.23 if (kind == "Soldier" or kind == "Human") else 1.5
	for pos in [Vector3(-spread,hip,0),Vector3(spread,hip,0),Vector3(-arm_spread,shoulder,0),Vector3(arm_spread,shoulder,0),Vector3(0,1.65,0.7)]:
		var joint := Node3D.new()
		body.add_child(joint)
		joint.position = pos
		pivots.append(joint)
	var human_rig: bool = kind == "Human" or kind == "Soldier"
	if human_rig:
		for side in [-1.0,1.0]:
			var knee := Node3D.new()
			var leg_index: int = 0 if side < 0 else 1
			pivots[leg_index].add_child(knee)
			knee.position = Vector3(side*0.128,0.47,-0.015)-pivots[leg_index].position
			pivots.append(knee)
		for side in [-1.0,1.0]:
			var elbow := Node3D.new()
			var arm_index: int = 2 if side < 0 else 3
			pivots[arm_index].add_child(elbow)
			elbow.position = Vector3(side*0.31,1.12,-0.01)-pivots[arm_index].position
			pivots.append(elbow)
	for part in parts:
		if not part is MeshInstance3D: continue
		var m := part as MeshInstance3D
		var pos := m.position
		if m.material_override is StandardMaterial3D:
			var surface := m.material_override as StandardMaterial3D
			if not surface.emission_enabled:
				if is_mech(kind) or kind.contains("Cyborg"):
					if surface.albedo_color.get_luminance() < 0.11:
						surface.metallic = 0.15
						surface.roughness = 0.79
					else:
						texture_surface(surface,"metal")
				elif is_kaiju(kind):
					if surface.albedo_color.r > 0.62 and surface.albedo_color.g > 0.58 and surface.albedo_color.b > 0.48:
						surface.roughness = 0.63
						surface.normal_scale = 0.17
					else:
						texture_surface(surface,"skin")
		var target: Node3D = body
		if m.has_meta("wing_side"): target = pivots[2 if float(m.get_meta("wing_side"))<0.0 else 3]
		elif is_kaiju(kind) and pos.z > 0.75 and absf(pos.x)<0.7: target = pivots[4]
		elif (kind == "Soldier" or kind == "Human") and absf(pos.x)>0.20 and pos.y>0.79: target = pivots[2 if pos.x<0 else 3]
		elif pos.y < hip and absf(pos.x)>0.09: target = pivots[0 if pos.x<0 else 1]
		elif absf(pos.x)> (0.27 if (kind == "Soldier" or kind == "Human") else 1.25) and pos.y>hip: target = pivots[2 if pos.x<0 else 3]
		if human_rig:
			if absf(pos.x)>0.08 and absf(pos.x)<0.22 and pos.y<0.47:
				target = pivots[5 if pos.x<0 else 6]
			elif absf(pos.x)>0.28 and pos.y<1.12 and pos.y>0.78:
				target = pivots[7 if pos.x<0 else 8]
		m.reparent(target,true)
	n.set_meta("rig_body",body)
	n.set_meta("rig_joints",pivots)
	n.set_meta("rig_phase",0.0)
	n.set_meta("rig_kind",kind)

func animate_rig(n: Node3D, delta: float, moving: bool, swimming: bool) -> void:
	if not n.has_meta("rig_body"): return
	var body: Node3D = n.get_meta("rig_body")
	var joints: Array = n.get_meta("rig_joints")
	var phase: float = n.get_meta("rig_phase")
	phase += delta*(7.0 if moving else 2.0)
	n.set_meta("rig_phase",phase)
	var amount: float = lerpf(float(n.get_meta("gait_blend",0.0)),1.0 if moving else 0.0,minf(delta*7.0,1.0))
	n.set_meta("gait_blend",amount)
	if not moving:
		body.scale.y = 1.0 + sin(phase)*0.003
	else:
		body.scale.y = lerpf(body.scale.y,1.0,minf(delta*8.0,1.0))
	var swing := sin(phase)*0.55*amount
	var blend := minf(1.0,delta*12.0)
	var rig_kind: String = String(n.get_meta("rig_kind", ""))
	var serpent: bool = rig_kind == "Sea Kaiju"
	var flying: bool = rig_kind == "Air Mech" or rig_kind == "Winged Kaiju"
	var winged: bool = rig_kind == "Winged Kaiju"
	if rig_kind == "Human" or rig_kind == "Soldier": swing *= 0.68
	body.position.y = lerpf(body.position.y,(0.55 + sin(phase*2.4)*0.35) if winged else (0.35 + sin(phase*1.5)*0.18) if flying else absf(sin(phase))*(0.035 if rig_kind == "Human" or rig_kind == "Soldier" else 0.14)*amount if not swimming else sin(phase)*(0.22 if serpent else 0.16),blend)
	body.rotation.x = lerpf(body.rotation.x,-0.22 if winged else -0.1 if flying else 0.52 if serpent and swimming else 0.38 if swimming else 0.05*amount,blend)
	body.rotation.z = lerpf(body.rotation.z,cos(phase)*(0.12 if serpent else 0.045)*amount,blend)
	joints[0].rotation.x = lerpf(joints[0].rotation.x,0.08*sin(phase*0.5) if serpent else (swing if not swimming else -0.3+swing*0.25),blend)
	joints[1].rotation.x = lerpf(joints[1].rotation.x,-0.08*sin(phase*0.5) if serpent else (-swing if not swimming else -0.3-swing*0.25),blend)
	joints[2].rotation.x = lerpf(joints[2].rotation.x,-0.85 + sin(phase*3.0)*0.55 if winged else 0.18*sin(phase*0.9) if serpent else -swing*0.65,blend)
	joints[3].rotation.x = lerpf(joints[3].rotation.x,-0.85 - sin(phase*3.0)*0.55 if winged else -0.18*sin(phase*0.9) if serpent else swing*0.65,blend)
	if joints.size() == 9:
		joints[5].rotation.x = lerpf(joints[5].rotation.x,maxf(0.0,-sin(phase))*0.68*amount,blend)
		joints[6].rotation.x = lerpf(joints[6].rotation.x,maxf(0.0,sin(phase))*0.68*amount,blend)
		joints[7].rotation.x = lerpf(joints[7].rotation.x,-0.10-maxf(0.0,sin(phase))*0.28*amount,blend)
		joints[8].rotation.x = lerpf(joints[8].rotation.x,-0.10-maxf(0.0,-sin(phase))*0.28*amount,blend)
	if winged:
		joints[2].rotation.z = sin(phase*2.4)*0.62
		joints[3].rotation.z = -sin(phase*2.4)*0.62
	joints[4].rotation.y = sin(phase)* (0.82 if serpent else 0.48 if swimming else 0.22)*amount
	joints[4].rotation.x = lerpf(joints[4].rotation.x,0.18*sin(phase*0.8) if serpent else 0.0,blend)


func aim_direction() -> Vector3:
	return Vector3(-sin(camera_yaw)*cos(camera_pitch),sin(camera_pitch),-cos(camera_yaw)*cos(camera_pitch))

func special_style(kind: String, variant: int) -> String:
	match kind:
		"Kaiju": return ["area","beam","air"][variant]
		"Sea Kaiju": return ["beam","single","area"][variant]
		"Winged Kaiju": return ["area","single","air"][variant]
		"Mech": return ["single","repair","air"][variant]
		"Ocean Mech": return ["single","repair","beam"][variant]
		"Air Mech": return ["air","repair","single"][variant]
		"Sentinel Cyborg": return ["area","area","single"][variant]
		"Blademaster Cyborg": return ["single","area","air"][variant]
	return "melee"

func show_special(style: String, origin: Vector3, aim: Vector3, reach: float, impact: Vector3, color: Color) -> void:
	if style == "beam":
		var beam := box_mesh(self,origin+aim*reach*0.5,Vector3(0.45,0.45,reach),color,true)
		beam.look_at(beam.position+aim,Vector3.UP)
		get_tree().create_timer(0.24).timeout.connect(beam.queue_free)
	elif style == "air":
		for i in range(5):
			var end := impact+Vector3(float(i-2)*2.0,0,0)
			var start := end+Vector3(-3,17,4)
			var missile := ball(self,start,Vector3(0.5,1.8,0.5),color,true)
			var tween := create_tween()
			tween.tween_property(missile,"position",end,0.22)
			tween.tween_callback(missile.queue_free)
		impact_flash(impact,color,9.0)
	elif style == "area":
		impact_flash(impact,color,9.0)
	elif style == "single":
		var bolt := ball(self,origin,Vector3(0.85,0.85,0.85),color,true)
		var tween := create_tween()
		tween.tween_property(bolt,"position",impact,0.14)
		tween.tween_callback(bolt.queue_free)
		impact_flash(impact,color,2.0)
	else:
		impact_flash(origin+aim*minf(reach,3.5),color,1.5)

func impact_flash(at: Vector3, color: Color, radius: float) -> void:
	if is_instance_valid(camera) and camera.global_position.distance_to(at) < 85.0:
		var dust := GPUParticles3D.new()
		dust.amount = 18
		dust.lifetime = 1.5
		dust.one_shot = true
		dust.explosiveness = 0.92
		var drift := ParticleProcessMaterial.new()
		drift.direction = Vector3.UP
		drift.spread = 80.0
		drift.initial_velocity_min = 0.6
		drift.initial_velocity_max = clampf(radius*1.2,1.0,6.0)
		drift.gravity = Vector3(0,0.35,0)
		drift.scale_min = 0.5
		drift.scale_max = 1.7
		dust.process_material = drift
		var puff := QuadMesh.new()
		puff.size = Vector2.ONE*clampf(radius*0.38,0.2,1.8)
		var smoke := StandardMaterial3D.new()
		smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smoke.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		smoke.albedo_texture = preload("res://art/dust50.png")
		smoke.albedo_color = Color(0.64,0.60,0.54,0.48)
		smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff.material = smoke
		dust.draw_pass_1 = puff
		dust.emitting = false
		add_child(dust)
		dust.position = at
		dust.emitting = true
		get_tree().create_timer(1.8).timeout.connect(dust.queue_free)
		var sparks := GPUParticles3D.new()
		sparks.amount = 24
		sparks.lifetime = 0.55
		sparks.one_shot = true
		sparks.explosiveness = 1.0
		var motion := ParticleProcessMaterial.new()
		motion.direction = Vector3.UP
		motion.spread = 120.0
		motion.initial_velocity_min = 2.0
		motion.initial_velocity_max = clampf(radius*4.0,3.0,18.0)
		motion.gravity = Vector3(0,-9.8,0)
		motion.scale_min = 0.4
		motion.scale_max = 1.0
		sparks.process_material = motion
		var chip := BoxMesh.new()
		chip.size = Vector3(0.035,0.035,0.13)*clampf(radius,1.0,3.0)
		chip.material = material_for(color.lightened(0.35),true)
		sparks.draw_pass_1 = chip
		sparks.emitting = false
		add_child(sparks)
		sparks.position = at
		sparks.emitting = true
		get_tree().create_timer(0.85).timeout.connect(sparks.queue_free)
	var flash := ball(self,at,Vector3.ONE*0.4,color,true)
	var tween := create_tween()
	var target_scale := flash.scale*radius*3.0
	tween.tween_property(flash,"scale",target_scale,0.22)
	tween.tween_callback(flash.queue_free)

func build_headquarters(index: int) -> void:
	var cp: Vector3 = CITY_POS[index]
	box_mesh(self,cp+Vector3(0,0.6,-34),Vector3(18,1.2,18),Color("3b4d66"))
	box_mesh(self,cp+Vector3(0,5.5,-34),Vector3(7,9,7),Color("4b617a"))
	ball(self,cp+Vector3(0,8.9,-34),Vector3(4.4,4.4,4.4),Color("ff9744"),true)
	for side in [-1.0,1.0]:
		box_mesh(self,cp+Vector3(side*8.5,3.6,-34),Vector3(3.5,6.0,3.5),Color("536b86"))
		box_mesh(self,cp+Vector3(side*8.5,8.2,-34),Vector3(2.2,2.2,2.2),Color("7be5ff"),true)
	var sign := Label3D.new()
	sign.text = "HEADQUARTERS / GENESIS CORE ACCESS"
	sign.font_size = 36
	sign.pixel_size = 0.025
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(sign)
	sign.position = cp+Vector3(0,13,-34)
	for i in range(PROFESSIONS.size()):
		var mentor := monster("Soldier",Color.from_hsv(float(i)/12.0,0.35,0.65))
		mentor.position = cp+Vector3(-10.0+float(i%2)*20.0,0,-16.0+float(i/2)*6.5)
		var label := Label3D.new()
		label.text = PROFESSIONS[i]+" mentor"
		label.font_size = 24
		label.pixel_size = 0.018
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mentor.add_child(label)
		label.position.y = 2.4

func visit_mentor() -> void:
	if is_kaiju(form_name):
		say("Human professions are for human defenders.")
		return
	for cp in CITY_POS:
		if player.position.distance_to(cp) < 130.0:
			profession = PROFESSIONS[mentor_cursor]
			mentor_cursor = (mentor_cursor+1)%PROFESSIONS.size()
			say("Trained with a mentor: "+profession,4.0)
			return
	say("Visit a city headquarters to train.")

func story_report() -> void:
	var lore: Array[String] = ["Humanity discovered ancient technology it can power but cannot recreate.","The first Genesis Core was forged from Earth's core beneath headquarters.","Four equal cities must unite against the titans.","Research yourself and combine all twenty trees to become Chameleon.","The next frontier is space. Space travel is not yet playable."]
	say(CHAPTERS[story_chapter]+": "+lore[story_chapter],8.0)

const FACADE_TEX = preload("res://art/facade_36.png")
var facade_materials: Array[StandardMaterial3D] = []

var modern_facades: Array[ShaderMaterial] = []

func dress_tower(b: MeshInstance3D, size: Vector3, variant: int) -> void:
	if facade_materials.is_empty():
		for shade in [Color("a7b0b8"), Color("8c9ba5"), Color("b9b7af")]:
			var mat := StandardMaterial3D.new()
			mat.albedo_texture = FACADE_TEX
			mat.albedo_color = shade
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3.ONE*0.085
			mat.metallic = 0.18
			mat.roughness = 0.48
			facade_materials.append(mat)
	if modern_facades.is_empty():
		for shade in [Color("a7b0b8"),Color("8c9ba5"),Color("b9b7af"),Color("75838d")]:
			var modern := ShaderMaterial.new()
			modern.shader = preload("res://art/facade_40.gdshader")
			modern.set_shader_parameter("wall_tint",shade)
			modern.set_shader_parameter("facade_type",float(modern_facades.size()))
			modern_facades.append(modern)
	b.material_override = modern_facades[variant%4]
	var trim: Color = [Color("7fa7bb"),Color("a89a86"),Color("869a8f")][variant%3]
	for side in [-1.0,1.0]:
		box_mesh(b,Vector3(side*size.x*0.48,0,0),Vector3(0.8,size.y*0.96,size.z*0.12),Color("e7eff7"))
		box_mesh(b,Vector3(side*size.x*0.35,0,-size.z*0.51),Vector3(0.22,size.y*0.92,0.12),trim,false)
	if size.y > 40.0:
		box_mesh(b,Vector3(0,size.y*0.5+1.1,0),Vector3(size.x*1.04,1.3,size.z*1.04),Color("c4d9e8"))

	box_mesh(b,Vector3(0,size.y*0.5+0.3,0),Vector3(size.x*0.86,0.6,size.z*0.86),Color("596168"))
	if size.y > 55.0:
		box_mesh(b,Vector3(0,size.y*0.5+2.0,0),Vector3(size.x*0.48,3.4,size.z*0.48),Color("4b5966"))
		box_mesh(b,Vector3(0,size.y*0.5+4.4,0),Vector3(0.3,2.0,0.3),Color("e64f35"),true)

	if size.y > 45.0:
		for level_fraction in [0.18,0.65]:
			box_mesh(b,Vector3(0,size.y*(float(level_fraction)-0.5),0),Vector3(size.x*1.015,0.35,size.z*1.015),Color("78838a"))
		box_mesh(b,Vector3(0,size.y*0.5+1.8,0),Vector3(size.x*0.30,3.2,size.z*0.34),Color("48525b"))
	var base_y: float = -size.y*0.5
	if size.y > 12.0:
		for side in [-1.0,1.0]:
			var column_trim := box_mesh(b,Vector3(side*minf(size.x*0.22,3.5),base_y+1.7,-size.z*0.535),Vector3(0.24,3.4,0.24),Color("565b60"))
			column_trim.visibility_range_end = 180.0
		var transom := box_mesh(b,Vector3(0,base_y+2.65,-size.z*0.538),Vector3(minf(4.0,size.x*0.28),0.065,0.07),Color("a6a9a8"))
		transom.visibility_range_end = 150.0
	# Recessed-looking entrance trim and structural facade mullions.
	for side in [-1.0,1.0]:
		for fraction in [-0.32,0.0,0.32]:
			var mullion := box_mesh(b,Vector3(size.x*float(fraction),0,side*size.z*0.505),Vector3(0.14,size.y*0.92,0.17),Color("737d84"))
			mullion.visibility_range_end = 650.0
			var side_mullion := box_mesh(b,Vector3(side*size.x*0.505,0,size.z*float(fraction)),Vector3(0.17,size.y*0.92,0.14),Color("737d84"))
			side_mullion.visibility_range_end = 650.0
	if size.y > 24.0:
		var glazing := box_mesh(b,Vector3(0,base_y+2.2,-size.z*0.506),Vector3(size.x*0.76,3.0,0.12),Color("52636a"))
		var glass_mat := glazing.material_override as StandardMaterial3D
		glass_mat.roughness = 0.19
		glass_mat.metallic = 0.45
		for j in range(1,5):
			box_mesh(b,Vector3((float(j)/5.0-0.5)*size.x*0.76,base_y+2.2,-size.z*0.51),Vector3(0.09,3.0,0.16),Color("a3a6a5"))
	box_mesh(b,Vector3(0,base_y+1.65,0),Vector3(size.x*1.04,3.3,size.z*1.04),Color("676c72"))
	box_mesh(b,Vector3(0,base_y+1.45,-size.z*0.525),Vector3(minf(5.0,size.x*0.35),2.9,0.16),Color("24343e"))
	box_mesh(b,Vector3(0,base_y+3.2,-size.z*0.55),Vector3(minf(8.0,size.x*0.55),0.28,2.1),Color("8a9397"))
	if size.y > 30.0:
		for side in [-1.0,1.0]:
			box_mesh(b,Vector3(side*size.x*0.23,size.y*0.5+1.5,size.z*0.22),Vector3(size.x*0.22,2.0,size.z*0.24),Color("535e65"))

	for side in [-1.0,1.0]:
		var column := box_mesh(b,Vector3(side*size.x*0.35,base_y+1.6,-size.z*0.56),Vector3(0.65,3.2,0.65),Color("777d80"))
		column.visibility_range_end = 350.0
	var canopy := box_mesh(b,Vector3(0,base_y+3.6,-size.z*0.58),Vector3(minf(8.0,size.x*0.5),0.24,2.8),Color("53616a"))
	canopy.visibility_range_end = 500.0
	if size.y > 45.0:
		for floor_y in [-0.24,0.12,0.36]:
			var band := box_mesh(b,Vector3(0,size.y*floor_y,0),Vector3(size.x*1.015,0.35,size.z*1.015),Color("75808a"))
			band.visibility_range_end = 1000.0

func city_structure(pos: Vector3, size: Vector3, variant: int) -> void:
	var b := box_mesh(self,pos+Vector3(0,size.y*0.5,0),size,Color("8095a2"))
	dress_tower(b,size,variant)
	buildings.append({"node":b,"pos":Vector2(pos.x,pos.z),"half":Vector2(size.x,size.z)*0.5,"hp":140.0,"hp_max":140.0,"height":size.y,"facade":variant})

func zone_sign(at: Vector3, words: String) -> void:
	var label := Label3D.new()
	label.text = words
	label.font_size = 64
	label.pixel_size = 0.04
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)
	label.position = at+Vector3(0,6,0)

func build_extra_city(index: int) -> void:
	var cp: Vector3 = CITY_POS[index]
	box_mesh(self,cp+Vector3(0,-0.02,0),Vector3(720,0.1,600),Color("85827a"))
	# Road network and lane markings. The main avenue is kept clear.
	for lane in range(-300,301,60):
		box_mesh(self,cp+Vector3(lane,0.06,0),Vector3(15,0.08,600),Color("35383a"))
		box_mesh(self,cp+Vector3(0,0.06,lane),Vector3(720,0.08,15),Color("35383a"))
		for mark in range(-280,281,40):
			box_mesh(self,cp+Vector3(lane,0.115,mark),Vector3(0.28,0.025,7),Color("d4d0bf"))
			box_mesh(self,cp+Vector3(mark,0.115,lane),Vector3(7,0.025,0.28),Color("d4d0bf"))
	# Raised curbs and intermittent storm drains between intersections.
	for lane in range(-240,241,120):
		for block in range(-240,241,60):
			for side in [-1.0,1.0]:
				var curb := box_mesh(self,cp+Vector3(float(lane)+side*7.7,0.12,float(block)+30.0),Vector3(0.28,0.22,43.0),Color("a3a29b"))
				curb.visibility_range_end = 220.0
				var drain := box_mesh(self,cp+Vector3(float(lane)+side*7.1,0.13,float(block)+12.0),Vector3(0.42,0.035,0.8),Color("42464a"))
				drain.visibility_range_end = 90.0
	# Modern towers and mid-rise blocks around open streets.
	for x in range(-330,331,60):
		for z in range(-270,271,60):
			if abs(x)<50 and abs(z)<70: continue
			if z == -90 and abs(x)==90: continue
			var central: bool = abs(x)<180 and abs(z)<180
			var h: float = rng.randf_range(24,125) if central else rng.randf_range(8,35)
			city_structure(cp+Vector3(x,0,z),Vector3(rng.randf_range(20,35),h,rng.randf_range(20,35)),(index+int(abs(x)/60)+int(abs(z)/60))%4)
	# Landmark towers away from the spawning plaza.
	city_structure(cp+Vector3(-90,0,-90),Vector3(38,240,38),1)
	city_structure(cp+Vector3(90,0,-90),Vector3(32,180,32),2)
	zone_sign(cp+Vector3(0,30,0),CITY_NAMES[index]+" / CENTRAL DISTRICT")
	# Fortifications with four usable gates.
	for x in range(-340,341,20):
		if abs(x)<25: continue
		add_wall(cp+Vector3(x,7,302),Vector3(20,14,4))
		add_wall(cp+Vector3(x,7,-302),Vector3(20,14,4))
	for z in range(-280,281,20):
		if abs(z)<25: continue
		add_wall(cp+Vector3(-362,7,z),Vector3(4,14,20))
		add_wall(cp+Vector3(362,7,z),Vector3(4,14,20))
	# Suburbs, logistics and aviation outside the wall.
	for district in range(4):
		var center: Vector3 = cp + [Vector3(-570,0,0),Vector3(570,0,0),Vector3(0,0,520),Vector3(0,0,-520)][district]
		var names: Array[String] = ["RESIDENTIAL QUARTER","MECH INDUSTRIAL PARK","AIRFIELD","ENERGY RESEARCH CAMPUS"]
		box_mesh(self,center+Vector3(0,-0.015,0),Vector3(250,0.08,200),Color("6b706f"))
		zone_sign(center+Vector3(0,0,85),names[district])
		for j in range(6):
			var xx: float = -86.0+float(j%3)*86.0
			var zz: float = -48.0+float(j/3)*96.0
			if district==2: continue
			city_structure(center+Vector3(xx,0,zz),Vector3(32 if district==0 else 50,12 if district==0 else 20,30),district%3)
		if district==2:
			box_mesh(self,center+Vector3(0,0.08,0),Vector3(36,0.1,190),Color("303840"))
			for j in range(-80,81,20):
				box_mesh(self,center+Vector3(0,0.15,j),Vector3(0.6,0.03,10),Color("e5e5d9"))
			city_structure(center+Vector3(80,0,0),Vector3(36,16,60),1)
		if district==3:
			for j in range(5):
				var panel := box_mesh(self,center+Vector3(-70+j*35,2,0),Vector3(24,0.25,12),Color("294867"))
				panel.rotation.x = 0.3

func nearest_city() -> String:
	var best: float = INF
	var name_result: String = "Haven"
	for i in range(CITY_POS.size()):
		var cp: Vector3 = CITY_POS[i]
		var d: float = Vector2(cp.x,cp.z).distance_to(Vector2(player.position.x,player.position.z))
		if d < best:
			best = d
			name_result = CITY_NAMES[i]
	return name_result

func travel_city() -> void:
	city_index = (city_index+1)%4
	var cp: Vector3 = CITY_POS[city_index]
	player.position = outside_spawn(form_name,cp+Vector3(0,flight_altitude if is_flying(form_name) else 0,790))
	for unit in enemies+allies:
		if is_instance_valid(unit.node): unit.node.queue_free()
	enemies.clear()
	allies.clear()
	spawn_allies()
	spawn_wave()
	say("Arrived at "+CITY_NAMES[city_index],4.0)

func cycle_slot() -> void:
	slot_index = slot_index%10+1
	slot_button.text = "Character slot %d / 10 (cycle)" % slot_index
	refresh_unlock_menu()

func save_slot() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load("user://origins_slots.cfg")
	var key: String = str(slot_index)
	cfg.set_value(key,"kind",form_name)
	cfg.set_value(key,"chapter",story_chapter)
	cfg.set_value(key,"profession",profession)
	cfg.set_value(key,"credits",credits)
	cfg.set_value(key,"level",level)
	cfg.set_value(key,"max_health",max_health)
	cfg.set_value(key,"fused",fused)
	cfg.set_value(key,"fortress",fortress_fused)
	cfg.set_value(key,"void",void_fused)
	if cfg.save("user://origins_slots.cfg") == OK: say("Character saved to slot %d" % slot_index)
	else: say("Save failed")

func restore_slot(kind: String) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load("user://origins_slots.cfg") != OK: return
	var key: String = str(slot_index)
	credits = int(cfg.get_value(key,"credits",0))
	profession = str(cfg.get_value(key,"profession","Untrained"))
	if cfg.get_value(key,"kind","") != kind: return
	story_chapter = clampi(int(cfg.get_value(key,"chapter",0)),0,4)
	profession = str(cfg.get_value(key,"profession","Untrained"))
	credits = int(cfg.get_value(key,"credits",0))
	level = int(cfg.get_value(key,"level",0))
	max_health = float(cfg.get_value(key,"max_health",max_health))
	health = max_health
	fused.assign(cfg.get_value(key,"fused",[]))
	fortress_fused = bool(cfg.get_value(key,"fortress",false))
	void_fused = bool(cfg.get_value(key,"void",false))


const LAND_CHUNK: float = 420.0
var scenery_chunks: Dictionary = {}
var last_chunk := Vector2i(999999,999999)
var local_tree_mesh: Mesh
var local_trunk_mesh: CylinderMesh
var local_rock_mesh: Mesh
var natural_crown: Mesh
var natural_grass: BoxMesh
var natural_grass_mat: StandardMaterial3D
var local_tree_mat: StandardMaterial3D
var local_trunk_mat: StandardMaterial3D
var local_rock_mat: StandardMaterial3D

func natural_material(m: StandardMaterial3D, tex: Texture2D, normal_tex: Texture2D, tiling: float) -> void:
	m.albedo_texture = tex
	m.normal_texture = normal_tex
	m.normal_enabled = true
	m.normal_scale = 0.55
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * tiling
	m.roughness = 0.9
	m.metallic = 0.0

func update_local_landscape() -> void:
	var key := Vector2i(floori(player.position.x/LAND_CHUNK),floori(player.position.z/LAND_CHUNK))
	if key == last_chunk: return
	last_chunk = key
	if local_tree_mesh == null:
		local_tree_mesh = preload("res://art/pine_37.obj")
		local_trunk_mesh = CylinderMesh.new()
		local_trunk_mesh.top_radius = 0.25
		local_trunk_mesh.bottom_radius = 0.5
		local_trunk_mesh.height = 5.0
		local_rock_mesh = preload("res://art/rock_37.obj")
		local_tree_mat = material_for(Color("3e5832"))
		local_tree_mat.roughness = 0.98
		local_trunk_mat = material_for(Color("67523d"))
		local_rock_mat = material_for(Color("7c8078"))
		natural_crown = preload("res://art/crown_37.obj")
		natural_grass = BoxMesh.new()
		natural_grass.size = Vector3(0.15,0.48,0.15)
		natural_grass_mat = material_for(Color("687d41"))
		natural_material(local_rock_mat,preload("res://art/stone_37.png"),preload("res://art/stone_37_normal.png"),0.7)
		natural_material(local_trunk_mat,preload("res://art/bark_37.png"),preload("res://art/bark_37_normal.png"),1.2)
		natural_material(local_tree_mat,preload("res://art/foliage_37.png"),preload("res://art/foliage_37_normal.png"),1.4)
		local_rock_mat.albedo_color = Color("c4c4c0")
		local_trunk_mat.albedo_color = Color("c2b7a5")
		local_tree_mat.albedo_color = Color("b0c5a1")
	for old_key in scenery_chunks.keys():
		var k: Vector2i = old_key
		if absi(k.x-key.x)>1 or absi(k.y-key.y)>1:
			scenery_chunks[k].queue_free()
			scenery_chunks.erase(k)
	for dx in range(-1,2):
		for dz in range(-1,2):
			var k := key+Vector2i(dx,dz)
			if scenery_chunks.has(k): continue
			var root := Node3D.new()
			add_child(root)
			scenery_chunks[k] = root
			add_grass_patch(root,k)
			var local_rng := RandomNumberGenerator.new()
			local_rng.seed = hash(k)+2345678
			for i in range(16):
				var x: float = (float(k.x)+local_rng.randf())*LAND_CHUNK
				var z: float = (float(k.y)+local_rng.randf())*LAND_CHUNK
				if x < -EDGE or x > EDGE or absf(z)>EDGE: continue
				var near_city: bool = false
				for cp in CITY_POS:
					if Vector2(x,z).distance_to(Vector2(cp.x,cp.z))<850.0: near_city = true
				if near_city: continue
				if x < SHORE-15.0:
					if i % 5 == 0:
						local_detail(root,local_rock_mesh,local_rock_mat,Vector3(x,0.6,z),Vector3(3.4,1.7,2.6))
						continue
					var height_scale: float = local_rng.randf_range(0.6,1.5)
					local_detail(root,local_trunk_mesh,local_trunk_mat,Vector3(x,2.5*height_scale,z),Vector3.ONE*height_scale)
					if i % 2 == 0:
						for branch in range(4):
							var a: float = float(branch)*TAU/4.0
							local_detail(root,natural_crown,local_tree_mat,Vector3(x+cos(a)*1.6,5.0*height_scale,z+sin(a)*1.6),Vector3(4.5,4.0,4.5)*height_scale)
						local_detail(root,natural_crown,local_tree_mat,Vector3(x,7.2*height_scale,z),Vector3(4.7,4.5,4.7)*height_scale)
					else:
						local_detail(root,local_tree_mesh,local_tree_mat,Vector3(x,6.5*height_scale,z),Vector3(6.8,9,6.8)*height_scale)
						local_detail(root,local_tree_mesh,local_tree_mat,Vector3(x,9.5*height_scale,z),Vector3(6.8,9,6.8)*height_scale*0.68)
				elif x > SHORE+15.0:
					local_detail(root,local_rock_mesh,local_rock_mat,Vector3(x,-18,z),Vector3(8,4,10))

func local_detail(root: Node3D, mesh: Mesh, mat: Material, at: Vector3, size: Vector3) -> void:
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = mat
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(item)
	item.position = at
	item.scale = size

func outside_spawn(kind: String, requested: Vector3) -> Vector3:
	var base := domain_position(requested,kind)
	for attempt in range(64):
		var candidate := base
		if attempt > 0:
			var angle := float(attempt)*2.399963
			var radius := 35.0+float(attempt)*18.0
			candidate += Vector3(cos(angle)*radius,0,sin(angle)*radius)
		candidate = domain_position(candidate,kind)
		var inside := false
		for center in CITY_POS:
			if absf(candidate.x-center.x)<740.0 and absf(candidate.z-center.z)<690.0:
				inside = true
				break
		if inside: continue
		var checked := move_clear(candidate,kind)
		if checked.x != INF: return checked
	return domain_position(CITY_POS[city_index]+Vector3(0,base.y,1100),kind)


func build_modern_streets(index: int) -> void:
	var cp: Vector3 = CITY_POS[index]
	# Contemporary sidewalks, curb ramps, street furniture, and marked crossings.
	for side in [-1.0,1.0]:
		var sidewalk := box_mesh(self,cp+Vector3(side*10.0,0.13,0),Vector3(4.0,0.16,596.0),Color("a5a29a"))
		texture_surface(sidewalk.material_override as StandardMaterial3D,"concrete")
		for joint in range(-290,291,10):
			var expansion := box_mesh(self,cp+Vector3(side*10.0,0.213,float(joint)),Vector3(3.85,0.006,0.035),Color("777771"))
			expansion.visibility_range_end = 85.0
		for z in range(-270,271,60):
			var at := cp+Vector3(side*11.5,0,float(z)+15.0)
			box_mesh(self,at+Vector3(0,3.4,0),Vector3(0.14,6.8,0.14),Color("55595c"))
			box_mesh(self,at+Vector3(-side*0.7,6.7,0),Vector3(1.55,0.14,0.22),Color("55595c"))
			box_mesh(self,at+Vector3(-side*1.3,6.59,0),Vector3(0.45,0.10,0.25),Color("e2dfce"))
			box_mesh(self,at+Vector3(side*1.0,0.35,3.0),Vector3(0.55,0.7,0.55),Color("414b48"))
			# Bus stop shelters use simple steel and glass-colored panels.
			if z%120 == 0:
				var shelter := at+Vector3(side*1.0,0,8.0)
				box_mesh(self,shelter+Vector3(0,2.5,0),Vector3(1.8,0.14,3.4),Color("424a4e"))
				for end in [-1.0,1.0]:
					box_mesh(self,shelter+Vector3(side*0.8,1.25,end*1.55),Vector3(0.1,2.5,0.1),Color("555e61"))
				box_mesh(self,shelter+Vector3(side*0.8,1.5,0),Vector3(0.08,1.7,2.9),Color("7c999f"))
				box_mesh(self,shelter+Vector3(side*0.4,0.45,0),Vector3(0.6,0.12,2.0),Color("8f7861"))
	for z in range(-240,241,120):
		for stripe in range(-6,7,2):
			box_mesh(self,cp+Vector3(float(stripe),0.13,float(z)+10.0),Vector3(0.85,0.025,3.4),Color("d6d4cc"))
	# Park on the western side of the central plaza, clear of existing buildings.
	var park := cp+Vector3(-33,0,-25)
	var lawn := box_mesh(self,park+Vector3(0,0.10,0),Vector3(20,0.12,28),Color("647950"))
	texture_surface(lawn.material_override as StandardMaterial3D,"ground")
	for j in range(4):
		var tree_pos := park+Vector3(-6.0+float(j%2)*12.0,0,-8.0+float(j/2)*12.0)
		box_mesh(self,tree_pos+Vector3(0,2.0,0),Vector3(0.35,4.0,0.35),Color("655044"))
		ball(self,tree_pos+Vector3(0,4.2,0),Vector3(4.1,3.7,3.9),Color("526f43"))
		ball(self,tree_pos+Vector3(0.7,5.0,0.4),Vector3(3.0,2.8,2.9),Color("617c4d"))
	# Parked contemporary vehicles in a lot outside the main road, purely scenery.
	var lot := cp+Vector3(35,0,25)
	box_mesh(self,lot+Vector3(0,0.10,0),Vector3(19,0.12,24),Color("373c40"))
	for j in range(4):
		var car := lot+Vector3(-5.0+float(j%2)*10.0,0,-6.0+float(j/2)*8.0)
		var paint: Color = [Color("a9acaf"),Color("394b5e"),Color("777875"),Color("72463e")][j]
		modern_vehicle(car,paint)



func contemporary_sign(at: Vector3, words: String) -> void:
	var sign := Label3D.new()
	sign.text = words
	sign.font_size = 40
	sign.pixel_size = 0.012
	sign.modulate = Color("e8e5dc")
	add_child(sign)
	sign.position = at

func build_contemporary_districts(index: int) -> void:
	var cp: Vector3 = CITY_POS[index]
	# Real-world road connections between the city and its existing outer districts.
	for side in [-1.0,1.0]:
		box_mesh(self,cp+Vector3(side*465.0,0.045,0),Vector3(208,0.08,14),Color("34373a"))
		box_mesh(self,cp+Vector3(0,0.045,side*410.0),Vector3(14,0.08,216),Color("34373a"))
		for j in range(5):
			box_mesh(self,cp+Vector3(side*(374.0+float(j)*39.0),0.10,0),Vector3(7,0.025,0.18),Color("d7c38b"))
			box_mesh(self,cp+Vector3(0,0.10,side*(320.0+float(j)*40.0)),Vector3(0.18,0.025,7),Color("d7c38b"))
	# Neighborhood homes in an unused area west of the existing residential quarter.
	for i in range(4):
		var at := cp+Vector3(-775.0,0,-105.0+float(i)*70.0)
		var wall_color: Color = [Color("b1a99a"),Color("928477"),Color("bab9af"),Color("8b9290")][i]
		var home := box_mesh(self,at+Vector3(0,2.6,0),Vector3(13,5.2,10),wall_color)
		texture_surface(home.material_override as StandardMaterial3D,"concrete")
		for side in [-1.0,1.0]:
			var roof := box_mesh(home,Vector3(side*3.45,3.2,0),Vector3(7.7,0.25,11),Color("44484b"))
			roof.rotation.z = -side*0.26
			box_mesh(home,Vector3(side*3.7,0.3,-5.03),Vector3(2.2,1.5,0.08),Color("52656c"))
		box_mesh(home,Vector3(0,-1.45,-5.04),Vector3(1.1,2.3,0.1),Color("514c45"))
		buildings.append({"node":home,"pos":Vector2(at.x,at.z),"half":Vector2(6.5,5),"hp":100.0,"hp_max":100.0,"height":5.2})
		box_mesh(self,at+Vector3(0,0.06,-8),Vector3(3,0.09,6),Color("a5a29a"))
	# Small commercial storefronts in the open central plaza, clear of the main avenue.
	for i in range(3):
		var at := cp+Vector3(23.0,0,-48.0+float(i)*17.0)
		var shop := box_mesh(self,at+Vector3(0,2.4,0),Vector3(9,4.8,12),Color("8b8982"))
		box_mesh(shop,Vector3(-4.54,-0.3,0),Vector3(0.08,2.8,8.0),Color("526b75"))
		box_mesh(shop,Vector3(-5.0,1.1,0),Vector3(1.1,0.18,10),Color("454e54"))
		buildings.append({"node":shop,"pos":Vector2(at.x,at.z),"half":Vector2(4.5,6),"hp":100.0,"hp_max":100.0,"height":4.8})
		var names: Array[String] = ["MARKET","PHARMACY","CAFE"]
		contemporary_sign(at+Vector3(0,5.0,-6.1),names[i])
	# Subtle contemporary infrastructure at the airfield and industrial district.
	for i in range(3):
		var at := cp+Vector3(570.0,0,110.0+float(i)*18.0)
		var tank := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 5.0
		cylinder.bottom_radius = 5.0
		cylinder.height = 7.0
		cylinder.radial_segments = 20
		tank.mesh = cylinder
		tank.material_override = material_for(Color("969b9d"))
		add_child(tank)
		tank.position = at+Vector3(0,3.5,0)
		tank.visibility_range_end = 1200.0
		box_mesh(self,at+Vector3(0,7.1,0),Vector3(3,0.25,3),Color("555c60"))


# Familiar contemporary infrastructure, placed in each city's outer public district.
func build_everyday_earth(index: int) -> void:
	var cp: Vector3 = CITY_POS[index]
	var hub := cp+Vector3(-575,0,225)
	box_mesh(self,hub+Vector3(0,0.06,0),Vector3(190,0.12,120),Color("414447"))
	# Public services and everyday businesses, with street-facing windows.
	var names: Array[String] = ["MEDICAL CENTER","GROCERY","COMMUNITY LIBRARY"]
	for i in range(3):
		var at := hub+Vector3(-58.0+float(i)*58.0,0,-30)
		var b := box_mesh(self,at+Vector3(0,4,0),Vector3(42,8,24),Color("ada9a0"))
		texture_surface(b.material_override as StandardMaterial3D,"concrete")
		buildings.append({"node":b,"pos":Vector2(at.x,at.z),"half":Vector2(21,12),"hp":140.0,"hp_max":140.0,"height":8.0})
		for j in range(5):
			box_mesh(b,Vector3(-15.0+float(j)*7.5,-0.6,12.04),Vector3(5.5,3.0,0.08),Color("50616a"))
		box_mesh(b,Vector3(0,-2.2,12.1),Vector3(3,3.6,0.14),Color("35444c"))
		box_mesh(b,Vector3(0,0.1,13.2),Vector3(12,0.25,2.6),Color("666a6d"))
		var sign := Label3D.new()
		sign.text = names[i]
		sign.font_size = 64
		sign.pixel_size = 0.018
		b.add_child(sign)
		sign.position = Vector3(0,2.6,12.12)
	# Parking stalls, accessible space markings and planted islands.
	for i in range(12):
		var x := -81.0+float(i)*14.5
		box_mesh(self,hub+Vector3(x,0.135,26),Vector3(0.12,0.025,6),Color("d7d6ce"))
		if i%4 == 0:
			box_mesh(self,hub+Vector3(x,0.18,40),Vector3(5,0.25,7),Color("77835b"))
			ball(self,hub+Vector3(x,1.2,40),Vector3(3,1.8,3),Color("526641"))
	# Traffic signals on the central avenue, facing approaching traffic.
	for z in [-120.0,120.0]:
		for side in [-1.0,1.0]:
			var at := cp+Vector3(side*13,0,z+12.0)
			box_mesh(self,at+Vector3(0,2.9,0),Vector3(0.13,5.8,0.13),Color("62686b"))
			box_mesh(self,at+Vector3(-side*1.6,5.6,0),Vector3(3.4,0.15,0.15),Color("62686b"))
			var signal := box_mesh(self,at+Vector3(-side*3.1,5.1,0),Vector3(0.32,1.0,0.32),Color("303438"))
			for j in range(3):
				var tint: Color = [Color("67332f"),Color("71603b"),Color("68a66a")][j]
				ball(signal,Vector3(0,0.30-float(j)*0.30,-0.18),Vector3(0.20,0.20,0.08),tint,j==2)
	# A recognizable sports court and walking path in a separate neighborhood park.
	var park := cp+Vector3(-575,0,-225)
	box_mesh(self,park+Vector3(0,0.05,0),Vector3(110,0.10,75),Color("667b4b"))
	box_mesh(self,park+Vector3(0,0.12,0),Vector3(28,0.10,16),Color("786957"))
	for x in [-13.5,13.5]:
		box_mesh(self,park+Vector3(x,0.185,0),Vector3(0.12,0.025,15),Color("ded9ca"))
		box_mesh(self,park+Vector3(x,1.5,0),Vector3(0.12,3,0.12),Color("666c70"))
		box_mesh(self,park+Vector3(x,3.1,0),Vector3(0.13,1.1,1.8),Color("d6d9d4"))
	for z in [-7.5,7.5]:
		box_mesh(self,park+Vector3(0,0.185,z),Vector3(27,0.025,0.12),Color("ded9ca"))
	box_mesh(self,park+Vector3(0,0.185,0),Vector3(0.12,0.025,15),Color("ded9ca"))
	for z in [-30.0,30.0]:
		box_mesh(self,park+Vector3(0,0.12,z),Vector3(100,0.1,2.5),Color("b0ada3"))
		for x in [-40.0,-20.0,20.0,40.0]:
			box_mesh(self,park+Vector3(x,0.5,z+3),Vector3(1.8,0.12,0.48),Color("78624c"))
			for side in [-0.65,0.65]:
				box_mesh(self,park+Vector3(x+side,0.25,z+3),Vector3(0.10,0.5,0.35),Color("55595c"))

# Shared sculpted body geometry for contemporary street vehicles.
func modern_vehicle(at: Vector3, paint: Color) -> Node3D:
	var car := Node3D.new()
	add_child(car)
	car.position = at
	car.set_meta("beveled_armor",true)
	var shell := box_mesh(car,Vector3(0,0.69,0),Vector3(1.84,0.72,4.45),paint)
	shell.mesh = preload("res://art/sedan_body.obj")
	shell.position = Vector3.ZERO
	shell.scale = Vector3.ONE
	var finish := shell.material_override as StandardMaterial3D
	finish.metallic = 0.30
	finish.roughness = 0.27
	finish.clearcoat_enabled = true
	finish.clearcoat = 0.65
	finish.clearcoat_roughness = 0.16
	var cabin := box_mesh(car,Vector3(0,1.17,0.18),Vector3(1.52,0.65,2.36),Color("34454d"))
	cabin.mesh = preload("res://art/sedan_glass.obj")
	cabin.position = Vector3.ZERO
	cabin.scale = Vector3.ONE
	var glass := cabin.material_override as StandardMaterial3D
	glass.roughness = 0.12
	glass.metallic = 0.08
	box_mesh(car,Vector3(0,1.49,0.05),Vector3(1.27,0.07,0.95),paint)
	for side in [-1.0,1.0]:
		for axle in [-1.38,1.38]:
			var wheel := MeshInstance3D.new()
			var tire := CylinderMesh.new()
			tire.top_radius = 0.34
			tire.bottom_radius = 0.34
			tire.height = 0.23
			tire.radial_segments = 20
			wheel.mesh = preload("res://art/tire92.obj")
			var tire_mat := material_for(Color("252627"))
			tire_mat.albedo_texture = preload("res://art/rubber61.png")
			tire_mat.normal_texture = preload("res://art/rubber61_normal.png")
			tire_mat.roughness = 0.96
			wheel.material_override = tire_mat
			car.add_child(wheel)
			wheel.position = Vector3(side*0.91,0.35,axle)
			wheel.rotation.z = PI*0.5
			var hub := MeshInstance3D.new()
			var hub_shape := CylinderMesh.new()
			hub_shape.top_radius = 0.17
			hub_shape.bottom_radius = 0.17
			hub_shape.height = 0.16
			hub_shape.radial_segments = 32
			hub.mesh = hub_shape
			hub.material_override = material_for(Color("30363b"))
			car.add_child(hub)
			hub.position = Vector3(side*0.94,0.35,axle)
			hub.rotation.z = PI*0.5
			for spoke_index in range(5):
				var angle: float = TAU*float(spoke_index)/5.0
				var spoke := box_mesh(car,Vector3(side*1.027,0.35+cos(angle)*0.105,axle+sin(angle)*0.105),Vector3(0.024,0.21,0.038),Color("a0a6ab"))
				spoke.rotation.x = angle
				spoke.visibility_range_end = 100.0
		box_mesh(car,Vector3(side*0.64,0.72,-2.23),Vector3(0.48,0.15,0.055),Color("d9e1e2"))
		box_mesh(car,Vector3(side*0.64,0.72,2.23),Vector3(0.45,0.15,0.055),Color("963a35"))
		box_mesh(car,Vector3(side*0.96,1.12,-0.66),Vector3(0.24,0.14,0.22),paint)
	for side in [-1.0,1.0]:
		for door_z in [-0.55,0.70]:
			var handle := box_mesh(car,Vector3(side*0.915,0.94,door_z),Vector3(0.025,0.035,0.17),Color("9da3a5"))
			handle.visibility_range_end = 110.0
		var sill := box_mesh(car,Vector3(side*0.91,0.43,0),Vector3(0.035,0.09,2.45),Color("303438"))
		sill.visibility_range_end = 180.0
	box_mesh(car,Vector3(0,0.55,-2.24),Vector3(0.92,0.20,0.06),Color("22282b"))
	box_mesh(car,Vector3(0,0.61,2.24),Vector3(0.34,0.16,0.045),Color("e4e3da"))
	for child in car.get_children():
		if child is GeometryInstance3D:
			child.visibility_range_end = 260.0

	return car

func build_modern_corridor(index: int) -> void:
	var cp: Vector3 = CITY_POS[index]
	# Connect the human arrival area to the southern city gate.
	var road := box_mesh(self,cp+Vector3(0,0.035,680),Vector3(12,0.07,320),Color("3d4142"))
	texture_surface(road.material_override as StandardMaterial3D,"asphalt")
	for side in [-1.0,1.0]:
		box_mesh(self,cp+Vector3(side*5.65,0.085,680),Vector3(0.12,0.02,318),Color("d0d0c8"))
		box_mesh(self,cp+Vector3(side*7.8,0.05,680),Vector3(3.2,0.08,320),Color("8c8a80"))
	for j in range(20):
		box_mesh(self,cp+Vector3(0,0.085,526+float(j)*16),Vector3(0.14,0.025,7),Color("d2b56b"))
	# Roadside service station and shaded parking, west of the approach.
	var at := cp+Vector3(-65,0,680)
	box_mesh(self,at+Vector3(0,0.045,0),Vector3(72,0.09,54),Color("595b59"))
	var shop := box_mesh(self,at+Vector3(-12,2.8,-13),Vector3(32,5.6,16),Color("aaa69e"))
	buildings.append({"node":shop,"pos":Vector2(at.x-12,at.z-13),"half":Vector2(16,8),"hp":100.0,"hp_max":100.0,"height":5.6})
	for j in range(4):
		box_mesh(shop,Vector3(-12+float(j)*8,-0.3,8.04),Vector3(6.4,2.8,0.08),Color("485b63"))
	var canopy := box_mesh(self,at+Vector3(14,4.5,10),Vector3(22,0.45,13),Color("c5c7c5"))
	for x in [5.0,23.0]:
		for z in [5.0,15.0]:
			box_mesh(self,at+Vector3(x,2.2,z),Vector3(0.35,4.4,0.35),Color("666d70"))
	for j in range(3):
		modern_vehicle(at+Vector3(-22+float(j)*6,0,15),[Color("989fa3"),Color("343c42"),Color("786052")][j])
	contemporary_sign(at+Vector3(-12,4.8,-4.9),"TRAVEL CENTER")


func build_living_streets(index: int) -> void:
	var cp: Vector3 = CITY_POS[index]
	# Two-way traffic on the dedicated approach road, separate from combat spawns.
	for i in range(4):
		var lane: float = -3.0 if i < 2 else 3.0
		var heading: float = 1.0 if i < 2 else -1.0
		var car := modern_vehicle(cp+Vector3(lane,0.06,550.0+float(i%2)*140.0),[Color("c6c9ca"),Color("41474c"),Color("455e72"),Color("69534b")][i])
		car.rotation.y = PI if heading > 0.0 else 0.0
		road_traffic.append({"node":car,"center":cp,"direction":heading,"speed":10.0+float(i%2)*2.0})
	# Contemporary utilities, street lighting, bus stops and landscaped verges.
	for j in range(8):
		var z: float = 540.0+float(j)*40.0
		for side in [-1.0,1.0]:
			var at: Vector3 = cp+Vector3(side*10.5,0,z)
			box_mesh(self,at+Vector3(0,3.4,0),Vector3(0.14,6.8,0.14),Color("777d80"))
			box_mesh(self,at+Vector3(-side*0.8,6.7,0),Vector3(1.8,0.14,0.18),Color("777d80"))
			box_mesh(self,at+Vector3(-side*1.6,6.56,0),Vector3(0.55,0.15,0.28),Color("d9dcd7"))
			if j%2 == 0:
				box_mesh(self,at+Vector3(side*3.0,0.09,0),Vector3(4,0.16,12),Color("687c4c"))
				ball(self,at+Vector3(side*3.0,0.7,0),Vector3(2.4,1.2,2.4),Color("536b42"))
	for z in [570.0,750.0]:
		var at: Vector3 = cp+Vector3(14,0,z)
		box_mesh(self,at+Vector3(0,2.5,0),Vector3(3.8,0.18,2.2),Color("777d80"))
		for x in [-1.7,1.7]:
			box_mesh(self,at+Vector3(x,1.2,0.9),Vector3(0.10,2.4,0.10),Color("687176"))
		box_mesh(self,at+Vector3(0,1.3,0.95),Vector3(3.5,2.2,0.06),Color("a8b6b7"))
		box_mesh(self,at+Vector3(0,0.52,0.4),Vector3(2.8,0.14,0.45),Color("776b5c"))
		box_mesh(self,at+Vector3(2.8,0.55,0),Vector3(0.48,1.1,0.48),Color("4a5052"))

func update_road_traffic(delta: float) -> void:
	for entry in road_traffic:
		var car: Node3D = entry.node
		var cp: Vector3 = entry.center
		if not is_instance_valid(car): continue
		if player.position.distance_squared_to(cp+Vector3(0,0,680)) > 1500.0*1500.0: continue
		var next_z: float = car.position.z + float(entry.direction)*float(entry.speed)*delta
		if next_z > cp.z+835.0: next_z = cp.z+525.0
		if next_z < cp.z+525.0: next_z = cp.z+835.0
		car.position.z = next_z

func add_grass_patch(root: Node3D, key: Vector2i) -> void:
	var generator := RandomNumberGenerator.new()
	generator.seed = hash(key)+88523
	var transforms: Array[Transform3D] = []
	for i in range(900):
		var x := (float(key.x)+generator.randf())*LAND_CHUNK
		var z := (float(key.y)+generator.randf())*LAND_CHUNK
		if x < -EDGE or x > SHORE-15.0 or absf(z)>EDGE: continue
		var clear := true
		for center in CITY_POS:
			if Vector2(x,z).distance_to(Vector2(center.x,center.z)) < 900.0: clear = false
		if not clear: continue
		var basis := Basis(Vector3.UP,generator.randf_range(0.0,TAU)).scaled(Vector3(generator.randf_range(0.5,1.1),generator.randf_range(0.6,1.5),1.0))
		transforms.append(Transform3D(basis,Vector3(x,0.015,z)))
	if transforms.is_empty(): return
	var blade: Mesh = preload("res://art/grass82.obj")
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = blade
	batch.instance_count = transforms.size()
	for i in range(transforms.size()): batch.set_instance_transform(i,transforms[i])
	var grass := MultiMeshInstance3D.new()
	grass.multimesh = batch
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/grass_38.gdshader")
	grass.material_override = mat
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(grass)

# Local lights are disabled beyond the current district, avoiding city-wide light cost.
func build_night_lamps(index: int) -> void:
	var center: Vector3 = CITY_POS[index]
	for z in range(-255,266,60):
		var lamp := OmniLight3D.new()
		add_child(lamp)
		lamp.position = center+Vector3(10.2,6.3,float(z))
		lamp.light_color = Color("ffdeb2")
		lamp.omni_range = 22.0
		lamp.light_energy = 1.8
		lamp.shadow_enabled = false
		lamp.hide()
		local_lamps.append(lamp)
	for z in range(540,821,40):
		var lamp := OmniLight3D.new()
		add_child(lamp)
		lamp.position = center+Vector3(8.9,6.3,float(z))
		lamp.light_color = Color("ffdfb9")
		lamp.omni_range = 24.0
		lamp.light_energy = 1.8
		lamp.hide()
		local_lamps.append(lamp)

func update_daylight(delta: float) -> void:
	day_clock = fposmod(day_clock+delta/1440.0,1.0)
	lighting_tick += delta
	if lighting_tick < 0.25 and delta > 0.0: return
	lighting_tick = 0.0
	var altitude: float = sin((day_clock-0.25)*TAU)
	daylight = smoothstep(-0.12,0.25,altitude)
	var twilight: float = 1.0-smoothstep(0.0,0.55,absf(altitude))
	world_sun.rotation_degrees = Vector3(-maxf(3.0,absf(altitude)*70.0),day_clock*360.0-90.0,0.0)
	world_sun.light_energy = lerpf(0.055,1.05,daylight) * (1.0 if weather_mode == 0 else 0.48)
	world_sun.light_color = Color("aac4ef").lerp(Color("fff1df").lerp(Color("ffc498"),twilight*0.65),daylight)
	world_environment.ambient_light_energy = lerpf(0.22,0.48,daylight)
	world_sky.set_shader_parameter("daylight",daylight)
	for facade in modern_facades:
		facade.set_shader_parameter("night_amount",1.0-daylight)
	world_sky.set_shader_parameter("twilight",twilight)
	world_sky.set_shader_parameter("overcast",0.0 if weather_mode == 0 else 0.88)
	for lamp in local_lamps:
		lamp.visible = is_instance_valid(player) and daylight < 0.50 and lamp.position.distance_squared_to(player.position)<200.0*200.0

# Camera-local precipitation avoids allocating particles across the enormous map.
func make_precipitation(snow: bool) -> GPUParticles3D:
	var effect := GPUParticles3D.new()
	effect.amount = 1400 if snow else 2600
	effect.lifetime = 4.0 if snow else 1.35
	effect.local_coords = false
	effect.visibility_aabb = AABB(Vector3(-28,-35,-28),Vector3(56,60,56))
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(18,0.25,18)
	motion.direction = Vector3(0.14,-1,0.06)
	motion.spread = 22.0 if snow else 3.0
	motion.initial_velocity_min = 1.3 if snow else 16.0
	motion.initial_velocity_max = 2.8 if snow else 22.0
	motion.gravity = Vector3(0.4,-0.8,0.2) if snow else Vector3(0,-8,0)
	effect.process_material = motion
	var drop := BoxMesh.new()
	drop.size = Vector3(0.045,0.045,0.045) if snow else Vector3(0.012,0.36,0.012)
	var surface := StandardMaterial3D.new()
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	surface.albedo_color = Color(0.91,0.95,1.0,0.8) if snow else Color(0.64,0.75,0.84,0.38)
	drop.material = surface
	effect.draw_pass_1 = drop
	effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effect.emitting = false
	add_child(effect)
	return effect

func build_weather() -> void:
	weather_rain = make_precipitation(false)
	weather_snow = make_precipitation(true)

func apply_weather() -> void:
	if weather_surface != null:
		weather_surface.set_shader_parameter("wetness",1.0 if weather_mode == 1 else 0.0)
		weather_surface.set_shader_parameter("snow_cover",0.7 if weather_mode == 2 else 0.0)
	for i in range(wet_roads.size()):
		var mat: StandardMaterial3D = wet_roads[i]
		mat.roughness = 0.26 if weather_mode == 1 else 0.92
		mat.albedo_color = road_original_colors[i].darkened(0.30) if weather_mode == 1 else road_original_colors[i]
	lighting_tick = 1.0
	update_daylight(0.0)
	say(["Weather: clear","Weather: rain","Weather: snow"][weather_mode],3.0)
