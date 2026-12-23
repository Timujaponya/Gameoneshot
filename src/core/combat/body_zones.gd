class_name BodyZones
extends RefCounted
## Vücut bölgeleri (B2 Fiziksel isabet): baş, gövde, kollar, bacaklar.
## Her bölge karakterin yerel uzayında bir ya da iki kapsüldür. Görünüm de bu ölçüleri kullanır.

enum Zone { HEAD, TORSO, ARMS, LEGS }

const KEYS: Array[String] = ["head", "torso", "arms", "legs"]
const RADIUS := 0.38
const HEIGHT := 1.85
const EYE_HEIGHT := 1.6

## Kapsül başına: bölge, alt uç, üst uç, yarıçap. İleri -Z, sağ +X.
const CAPSULES: Array[Array] = [
	[Zone.HEAD, Vector3(0, 1.66, 0), Vector3(0, 1.72, 0), 0.14],
	[Zone.TORSO, Vector3(0, 1.02, 0), Vector3(0, 1.32, 0), 0.23],
	[Zone.ARMS, Vector3(-0.33, 0.95, -0.12), Vector3(-0.31, 1.38, 0), 0.08],
	[Zone.ARMS, Vector3(0.33, 0.95, -0.12), Vector3(0.31, 1.38, 0), 0.08],
	[Zone.LEGS, Vector3(-0.14, 0.1, 0), Vector3(-0.13, 0.78, 0), 0.1],
	[Zone.LEGS, Vector3(0.14, 0.1, 0), Vector3(0.13, 0.78, 0), 0.1],
]
