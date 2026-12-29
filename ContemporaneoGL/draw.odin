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

drawIndexed :: proc(index_type: IndexType, ibo: Memory, index_count: int, loc := #caller_location) {
	_draw_debug(index_type, ibo, index_count, loc)
	_bindBuffer(ibo, .Index)

	gl.DrawElements(
		LUT_TOPOLOGY_TO_OPENGL[ctx.current_swapchain.current_pipeline.topology],
		cast(i32)index_count,
		LUT_INDICES_TO_OPENGL[index_type],
		cast(rawptr)cast(uintptr)(ibo.offset)
	)
}

drawIndexedInstanced :: proc(index_type: IndexType, ibo: Memory, index_count, instance_count: int, loc := #caller_location) {
	_draw_debug(index_type, ibo, index_count, loc)
	_bindBuffer(ibo, .Index)

	gl.DrawElementsInstanced(
		LUT_TOPOLOGY_TO_OPENGL[ctx.current_swapchain.current_pipeline.topology],
		cast(i32)index_count,
		LUT_INDICES_TO_OPENGL[index_type],
		cast(rawptr)cast(uintptr)(ibo.offset),
		cast(i32)instance_count
	)
}

drawIndexedInstancedIndirect :: proc(cmd: CommandContext,
									 IndexType: IndexType,
									 ibo: Memory,
									 draw_cmds_buffer: Memory,
									 draw_start: int) {
	current_pipeline := ctx.current_swapchain.current_pipeline
	assert(current_pipeline != nil, "Call 'setPipeline'")
	_bindBuffer(ibo, .Index)
	_bindBuffer(draw_cmds_buffer, .DrawIndirectCommand)

	gl.DrawElementsIndirect(
		LUT_TOPOLOGY_TO_OPENGL[current_pipeline.topology],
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
	current_pipeline := ctx.current_swapchain.current_pipeline
	assert(current_pipeline != nil, "Call 'setPipeline'")
	_bindBuffer(ibo, .Index)
	_bindBuffer(draw_cmds_buffer, .DrawIndirectCommand)

	gl.MultiDrawElementsIndirect(
		LUT_TOPOLOGY_TO_OPENGL[current_pipeline.topology],
		LUT_INDICES_TO_OPENGL[IndexType],
		cast([^]gl.DrawElementsIndirectCommand)cast(uintptr)(draw_cmds_buffer.offset + draw_start * size_of(DrawIndirectCommand)),
		cast(i32)draw_count,
		0
	)
}


/* Type of OpenGL buffer memory that have to be manually in accordance to the VAO. */
_BindType :: enum {
	/* Index buffer (IBO). */
	Index,
	/* Draw Indirect Command (DIC). Enables multi-draw as well as indirect rendering. */
	DrawIndirectCommand,
}

/* Binds an IBO or a DIC to the current context. */
_bindBuffer :: proc(mem: Memory, binding: _BindType, loc := #caller_location) {
	ctx := ctx.current_swapchain
	if ctx.current_buffer[binding] == mem.id || mem.id == 0 {
		return
	}
	ctx.current_buffer[binding] = mem.id

	if binding == .Index {
		gl.VertexArrayElementBuffer(ctx.dummy_vao, mem.id)
	}
	else {
		gl.BindBuffer(gl.DRAW_INDIRECT_BUFFER, mem.id)
	}

	return
}

/* Binds an SSBO to a shader index. */
_bindShaderStorage :: proc(mem: Memory, index: i32, loc := #caller_location) {
	assert(index != -1, "Assign an index to this SSBO.", loc = loc)
	_validate_swapchain(loc)
	gl.BindBufferRange(gl.SHADER_STORAGE_BUFFER, cast(u32)index, mem.id, mem.offset, mem.size)
}

/* Binds GPU memory to a specific resource binding in the shader via the layout name. */
bindMemory :: proc(mem: Memory, p: ^Pipeline, name: string, loc := #caller_location) {
	i := getStorageBufferBinding(p, name, loc)
	assert(i != -1, "A valid SSBO layout name must be provided.", loc)
	_bindShaderStorage(mem, i, loc)
}

getStorageBufferBinding :: proc(p: ^Pipeline, name: string, loc := #caller_location) -> i32 {
	assert(p != nil, loc = loc)
	if p.resource_bindings == nil { return -1 }

	binding, is_ok := p.resource_bindings[name]
	return binding if is_ok else -1
}

import gl "vendor:OpenGL"