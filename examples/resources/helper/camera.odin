package helper


Camera :: struct {
	yaw, pitch: f32,

	forward, right, up: [3]f32,

	pos: [3]f32,
	fov: f32,
}

camera_init :: #force_inline proc(out: ^Camera, fov: f32 = 45) {
	out.fov = fov
	camera_updateFixed(out, {})
}

camera_updateFixed :: proc(camera: ^Camera, dt_look: [2]f32) {
	camera.yaw   += dt_look.x
	camera.pitch += dt_look.y
	camera.pitch = clamp(camera.pitch, -89, 89)

	sin_yaw, cos_yaw := math.sincos(math.to_radians(camera.yaw))
	sin_pitch, cos_pitch := math.sincos(math.to_radians(camera.pitch))

	camera.forward = {
		cos_pitch * sin_yaw,
		sin_pitch,
		-cos_pitch * cos_yaw
	}
	camera.forward = glsl.normalize(camera.forward)

	camera.right = glsl.normalize(glsl.cross(camera.forward, {0, 1, 0}))
	camera.up = glsl.cross(camera.right, camera.forward)
}

camera_updateRender :: proc(camera: ^Camera, target: glsl.vec3, camera_forward_amount: f32 = 30) {
	camera.pos = target
	camera.pos -= camera_forward_amount * camera.forward
}



camera_getProjection :: proc(camera: Camera,
                             aspect_ratio: f32,
                             cull_distance_near: f32 = 0.1,
                             cull_distance_far: f32 = 1000) -> glsl.mat4 {
	return glsl.mat4Perspective(math.to_radians(camera.fov), aspect_ratio, cull_distance_near, cull_distance_far)
}


camera_getView :: proc(camera: Camera) -> glsl.mat4 {
	return glsl.mat4LookAt(camera.pos, camera.pos + camera.forward, camera.up)
}


import "core:math"
import glsl "core:math/linalg/glsl"