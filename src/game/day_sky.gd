class_name DaySky
extends RefCounted
## Sade görünümde günün saatine göre güneş, gökyüzü ve sis; zengininkini LookAir yapar. Gece de rakip seçilecek kadar ışık kalır (B20 Okunabilirlik).

const DAY_SKY := Color(0.17, 0.2, 0.22)
const NIGHT_SKY := Color(0.03, 0.04, 0.06)
const CLOUD := Color(0.27, 0.29, 0.31)
const DUST := Color(0.31, 0.26, 0.2)
const FOG := 0.012
## Görüşün hiç kalmadığı havanın eklediği sis.
const THICKEST := 0.04
const DUSK := Color(0.95, 0.62, 0.42)


static func apply(sun: DirectionalLight3D, environment: Environment, climate: Climate, weather: Climate.Air) -> void:
	var dark := climate.darkness()
	var dusk := 1.0 - absf(dark * 2.0 - 1.0)
	sun.light_color = Color(0.86, 0.86, 0.84).lerp(Color(0.66, 0.74, 0.88), dark).lerp(DUSK, dusk * 0.5)
	sun.light_energy = lerpf(2.0, 1.0, dark)
	var sky := DAY_SKY.lerp(NIGHT_SKY, dark).lerp(DUSK * 0.28, dusk * 0.4)
	# Hava rengi ve sisi değiştirir; en kötüsünde bile yakındaki rakip seçilir (B20 Okunabilirlik).
	var cover := clampf((1.0 - weather.sight) * 1.6, 0.0, 1.0)
	sky = sky.lerp(CLOUD.lerp(DUST, weather.grit) * lerpf(1.0, 0.3, dark), cover)
	sun.light_energy *= lerpf(1.0, 0.5, cover)
	environment.fog_density = FOG + THICKEST * (1.0 - weather.sight)
	environment.background_color = sky
	environment.fog_light_color = sky.lightened(0.06)
	environment.ambient_light_color = Color(0.44, 0.48, 0.52).lerp(Color(0.33, 0.39, 0.47), dark)
	environment.ambient_light_energy = lerpf(0.85, 0.7, dark)


## Inner Domain'de saat ve hava yoktur.
static func apply_inside(sun: DirectionalLight3D, environment: Environment) -> void:
	environment.fog_density = FOG
	sun.light_color = Color(0.7, 0.7, 0.9)
	sun.light_energy = 0.7
	environment.background_color = Color(0.05, 0.04, 0.08)
	environment.fog_light_color = Color(0.09, 0.07, 0.13)
	environment.ambient_light_color = Color(0.42, 0.4, 0.55)
	environment.ambient_light_energy = 0.8
