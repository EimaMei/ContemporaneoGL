package ContemporaneoGL_extra


ShaderType :: enum {
	Vertex,
	Pixel,
}

pipeline_findSssboIndex :: proc(p: gpu.Pipeline, name: string) -> i32 {
	count: i32
	gl.GetProgramInterfaceiv(p.program, gl.SHADER_STORAGE_BLOCK, gl.ACTIVE_RESOURCES, &count)

	props := [?]u32{gl.NAME_LENGTH, gl.BUFFER_BINDING}

	for i in 0..<count {
		values: [len(props)]i32
		gl.GetProgramResourceiv(
			p.program, gl.SHADER_STORAGE_BLOCK, cast(u32)i,
			len(props), &props[0], len(values), nil, &values[0],
		)

		buffer: [256]u8
		gl.GetProgramResourceName(p.program, gl.SHADER_STORAGE_BLOCK, cast(u32)i, size_of(buffer), nil, raw_data(buffer[:]))

		if cast(string)buffer[0:values[0]-1] != name {
			continue
		}

		return values[1]
	}

	return -1
}


bindShaderStorage :: proc {
	gpu._bindShaderStorage,
	bindShaderStorage_noIndex
}


bindShaderStorage_noIndex :: proc(mem: Memory($T), loc := #caller_location) {
	gpu._bindShaderStorage(mem, mem.shader_storage.index, loc)
}


import gpu ".."
import gl "vendor:OpenGL"