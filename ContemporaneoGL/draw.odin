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


/* Binds GPU memory to a specific resource binding in the shader via the layout name or an index. */
bindMemory :: proc {
	bindMemory_name,
	bindMemory_index,
	bindMemory_nothing,
}

/* Binds GPU memory to a specific resource binding in the shader via the layout name. This is a fast and the most
 * convenient way to bind memory, though it's worth mentioning that the procedure obtains the index via a map in
 * 'pipeline_findResourceBinding'. More often than not this is negligible performance "loss". For allocators this problem
 * is largely bypasable via 'bindMemory_nothing'. */
bindMemory_name :: proc(mem: Memory, p: ^Pipeline, name: string, loc := #caller_location) {
	i := pipeline_findResourceBinding(p, name, loc)
	assert(i != -1, "A valid SSBO layout name must be provided.", loc)
	bindMemory_index(mem, i, loc)
}

/* Binds GPU memory to a specific resource binding stored inside the memory structure. (mem._blank/mem.shader_storage.index).
 * This is the fastest and a convenient way to bind memory, however it depends on 'mem._blank' not being -1 (which it is
 * by default) and having a valid index.
 *
 * Best way to utilize the procedure is to call 'mem_setResourceBinding' once. */
bindMemory_nothing:: proc(mem: Memory, loc := #caller_location) {
	bindMemory_index(mem, mem.shader_storage.index, loc)
}

/* Binds GPU memory to a specific resource binding in the shader via the layout name. This is the low-level call that
 * actually binds the memory to OpenGL. This is also the fastest, albeit the least convenient way to do it as you have to
 * manually insert the index (make sure to remember and to get it right)! */
bindMemory_index :: proc(mem: Memory, index: i32, loc := #caller_location) {
	assert(index != -1, "Assign a valid index to this SSBO.", loc = loc)
	_validate_swapchain(loc)
	gl.BindBufferRange(gl.SHADER_STORAGE_BUFFER, cast(u32)index, mem.id, mem.offset, mem.size)
}



drawIndexed :: proc(index_type: IndexType, ibo: Memory, index_count: int, loc := #caller_location) {
	_validate_draw(index_type, ibo, index_count, loc)
	_bindBuffer(ibo, .Index)

	gl.DrawElements(
		LUT_TOPOLOGY_TO_OPENGL[ctx.current_swapchain.current_pipeline.topology],
		cast(i32)index_count,
		LUT_INDICES_TO_OPENGL[index_type],
		cast(rawptr)cast(uintptr)(ibo.offset)
	)
}

drawIndexedInstanced :: proc(index_type: IndexType, ibo: Memory, index_count, instance_count: int, loc := #caller_location) {
	_validate_draw(index_type, ibo, index_count, loc)
	_bindBuffer(ibo, .Index)

	gl.DrawElementsInstanced(
		LUT_TOPOLOGY_TO_OPENGL[ctx.current_swapchain.current_pipeline.topology],
		cast(i32)index_count,
		LUT_INDICES_TO_OPENGL[index_type],
		cast(rawptr)cast(uintptr)(ibo.offset),
		cast(i32)instance_count
	)
}

drawIndexedInstancedIndirect :: proc(
	index_type: IndexType,
	indices: Memory,
	draw_cmds: Memory,
	draw_start: int,
	loc := #caller_location
) {
	_validate_draw(index_type, indices, 0, loc, ignore_count = true)
	_validate_buffer(loc, draw_cmds, 1, size_of(DrawIndirectCommand))
	_bindBuffer(indices, .Index)
	_bindBuffer(draw_cmds, .DrawIndirectCommand)

	gl.DrawElementsIndirect(
		LUT_TOPOLOGY_TO_OPENGL[ctx.current_swapchain.current_pipeline.topology],
		LUT_INDICES_TO_OPENGL[index_type],
		cast([^]gl.DrawElementsIndirectCommand)cast(uintptr)(draw_cmds.offset + draw_start * size_of(DrawIndirectCommand))
	)
}

drawIndexedInstancedIndirectMulti :: proc(
	index_type: IndexType,
	indices: Memory,
	draw_cmds: Memory,
	draw_start, draw_count: int,
	loc := #caller_location
) {
	_validate_draw(index_type, indices, 0, loc, ignore_count = true)
	_validate_buffer(loc, draw_cmds, draw_count, size_of(DrawIndirectCommand))
	_bindBuffer(indices, .Index)
	_bindBuffer(draw_cmds, .DrawIndirectCommand)

	gl.MultiDrawElementsIndirect(
		LUT_TOPOLOGY_TO_OPENGL[ctx.current_swapchain.current_pipeline.topology],
		LUT_INDICES_TO_OPENGL[index_type],
		cast([^]gl.DrawElementsIndirectCommand)cast(uintptr)(draw_cmds.offset + draw_start * size_of(DrawIndirectCommand)),
		cast(i32)draw_count,
		0
	)
}


import gl "vendor:OpenGL"