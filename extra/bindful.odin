package ContemporaneoGL_extra

BINDFUL_TEXTURE_SLOTS_NAME :: "CGL_TEXTURE_HEAP"

BindfulContext :: struct {
	textures_len, textures_max: int,
	textures: [32]u32,
}

bindful_makeContext :: proc(out: ^BindfulContext, arr_pipelines: ..gpu.Pipeline, loc := #caller_location) {
	if gpu.context_hasFeature(.BindlessTextures) {
		return
	}

	out.textures_len = 0
	out.textures_max = min(len(out.textures), gpu.ctx.info.texture_slot_count)

	slots: [len(out.textures)]i32
	for &slot, i in slots[:out.textures_max] { slot = cast(i32)i }

	for p, i in arr_pipelines {
		gl.UseProgram(p.program)

		texture_loc := gl.GetUniformLocation(p.program, BINDFUL_TEXTURE_SLOTS_NAME)
		if texture_loc == -1 {
			log.warnf("Pipeline %v does not have uniform %v.", i, BINDFUL_TEXTURE_SLOTS_NAME, location = loc)
			continue
		}

		gl.Uniform1iv(texture_loc, cast(i32)out.textures_max, raw_data(slots[:]))
	}
}

bindful_commitTextureSlots :: #force_inline proc(bindful: ^BindfulContext) {
	if gpu.context_hasFeature(.BindlessTextures) || bindful.textures_len == 0 {
		return
	}

	gl.BindTextures(0, cast(i32)bindful.textures_len, raw_data(bindful.textures[:]))
	bindful.textures_len = 0
}


bindful_queueTexture :: proc(bindful: ^BindfulContext, texture: gpu.Texture) -> (slot: int, should_renderer_flush: bool) {
	if gpu.context_hasFeature(.BindlessTextures) {
		return
	}

	i, has_found := slice.linear_search(bindful.textures[:bindful.textures_len], texture.id)
	if !has_found {
		i = bindful.textures_len
		if i == bindful.textures_max {
			return -1, true
		}

		bindful.textures[i] = texture.id
		bindful.textures_len += 1
	}

	return i, false
}


import gpu ".."

import "core:slice"
import "core:log"

import gl "vendor:OpenGL"