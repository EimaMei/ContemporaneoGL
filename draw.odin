package ContemporaneoGL


DrawIndirectCommand :: struct #all_or_none {
	index_count:    u32,
	instance_count: u32,

	base_index:     u32,
	base_vertex:    u32,
	base_instance:  u32,
}

IndexType :: enum i32 {
	Unsigned_8bit,
	Unsigned_16bit,
	Unsigned_32bit
}


drawIndexed :: proc(cmd: CommandContext, IndexType: IndexType, ibo: Memory, index_count: int) {
	assert(cmd.current_pipeline != nil, "Call 'setPipeline'")
	_bindBuffer(ibo, .Index)

	gl.DrawElements(
		LUT_TOPOLOGY_TO_OPENGL[cmd.current_pipeline.topology],
		cast(i32)index_count,
		LUT_INDICES_TO_OPENGL[IndexType],
		cast(rawptr)cast(uintptr)(ibo.offset)
	)
}

drawIndexedInstanced :: proc(cmd: CommandContext, IndexType: IndexType, ibo: Memory, index_count, instance_count: int) {
	assert(cmd.current_pipeline != nil, "Call 'setPipeline'")
	_bindBuffer(ibo, .Index)

	gl.DrawElementsInstanced(
		LUT_TOPOLOGY_TO_OPENGL[cmd.current_pipeline.topology],
		cast(i32)index_count,
		LUT_INDICES_TO_OPENGL[IndexType],
		cast(rawptr)cast(uintptr)(ibo.offset),
		cast(i32)instance_count
	)
}

drawIndexedInstancedIndirect :: proc(cmd: CommandContext,
									 IndexType: IndexType,
									 ibo: Memory,
									 draw_cmds_buffer: Memory,
									 draw_start: int) {
	assert(cmd.current_pipeline != nil, "Call 'setPipeline'")
	_bindBuffer(ibo, .Index)
	_bindBuffer(draw_cmds_buffer, .DrawIndirectCommand)

	gl.DrawElementsIndirect(
		LUT_TOPOLOGY_TO_OPENGL[cmd.current_pipeline.topology],
		LUT_INDICES_TO_OPENGL[IndexType],
		cast([^]gl.DrawElementsIndirectCommand)cast(uintptr)(draw_cmds_buffer.offset + draw_start * size_of(DrawIndirectCommand))
	)
}

drawIndexedInstancedIndirectMulti :: proc(cmd: CommandContext,
										  IndexType: IndexType,
										  ibo: Memory,
										  draw_cmds_buffer: Memory,
										  draw_start: int,
										  draw_count: int) {
	assert(cmd.current_pipeline != nil, "Call 'setPipeline'")
	_bindBuffer(ibo, .Index)
	_bindBuffer(draw_cmds_buffer, .DrawIndirectCommand)

	gl.MultiDrawElementsIndirect(
		LUT_TOPOLOGY_TO_OPENGL[cmd.current_pipeline.topology],
		LUT_INDICES_TO_OPENGL[IndexType],
		cast([^]gl.DrawElementsIndirectCommand)cast(uintptr)(draw_cmds_buffer.offset + draw_start * size_of(DrawIndirectCommand)),
		cast(i32)draw_count,
		0
	)
}


/* Type of OpenGL buffer memory. */
BufferType :: enum i32 {
	/* Shader storage buffer (SSBO). Memory that can be modifed by the user and then used in the shaders. */
	ShaderStorage,
	/* Index buffer (IBO). */
	Index,
	/* Draw Indirect Command (DIC). Enables multi-draw as well as indirect rendering. */
	DrawIndirectCommand,
}

/* Binds an IBO or a DIC to the current context. */
_bindBuffer :: proc(mem: Memory, binding: BufferType, loc := #caller_location) {
	assert(binding != .ShaderStorage)

	native_type := LUT_BUFFER_TYPE_TO_OPENGL[binding]
	if ctx.current[binding] == mem.id || mem.id == 0 {
		return
	}
	ctx.current[binding] = mem.id
	gl.BindBuffer(native_type, mem.id)

	return
}

/* Binds an SSBO to a shader index. */
_bindShaderStorage :: proc(mem: Memory, index: i32, loc := #caller_location) {
	assert(index != -1, "Assign an index to this SSBO.", loc = loc)
	gl.BindBufferRange(gl.SHADER_STORAGE_BUFFER, cast(u32)index, mem.id, mem.offset, mem.size)
}

/* Binds GPU memory to a specific resource binding in the shader via the layout name. */
bindMemory :: proc(mem: Memory, p: ^Pipeline, $name: cstring, loc := #caller_location) {
	i := getStorageBufferBinding(p, name, loc)
	assert(i != -1, "A valid SSBO layout name must be provided.", loc)
	_bindShaderStorage(mem, i, loc)
}

getStorageBufferBinding :: proc(p: ^Pipeline, $name: cstring, loc := #caller_location) -> (binding: i32) {
	binding = -1
	if p.program == 0 { error(.InvalidArgument, loc); return }
	if name == nil { error(.InvalidArgument, loc); return }

	index := gl.GetProgramResourceIndex(p.program, gl.SHADER_STORAGE_BLOCK, name)
	if transmute(i32)index == -1 { error(.InvalidArgument, loc); return }

	property: u32 = gl.BUFFER_BINDING
	gl.GetProgramResourceiv(p.program, gl.SHADER_STORAGE_BLOCK, index, 1, &property, 1, nil, &binding)

	return
}

import gl "vendor:OpenGL"