extends TestCase
## Üçüncü şahıs kamera (B2 Kamera) duvar dibinde.

const BODY := Vector3(0, 0, 0)
const HEAD := Vector3(0, 1.75, 0)
## Kafanın yarıçapı ve kameranın yakın kesme düzlemi için pay.
const CLEAR := 0.5

var _rig: CameraRig


func before_each() -> void:
	_rig = CameraRig.new()
	_rig.arena = CombatArena.new()
	tree.root.add_child(_rig)


func after_each() -> void:
	_rig.queue_free()
	await tree.process_frame


func test_camera_stays_out_of_the_head_with_a_wall_behind() -> void:
	_rig.arena.add_box(Vector3(0, 2, 0.9), Vector3(6, 4, 1))
	_rig.toggle(BODY)
	_rig.snap_to(BODY, 0.0)
	check(_rig.eye().distance_to(HEAD) > CLEAR, "Kamera kafanın içine girmez: %s" % _rig.eye())
	check(_rig.eye().z < 0.4, "Kamera duvarın önünde kalır: %s" % _rig.eye())


func test_camera_stays_in_front_of_a_wall_beside_the_shoulder() -> void:
	_rig.arena.add_box(Vector3(1.3, 2, 0), Vector3(1, 4, 12))
	_rig.toggle(BODY)
	_rig.snap_to(BODY, 0.0)
	check(_rig.eye().x < 0.8, "Kamera yandaki duvara girmez: %s" % _rig.eye())
	check(_rig.eye().distance_to(HEAD) > CLEAR, "Yandaki duvar kamerayı kafaya çekmez: %s" % _rig.eye())
