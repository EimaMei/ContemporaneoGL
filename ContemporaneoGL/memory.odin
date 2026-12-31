package ContemporaneoGL


/*
 * Structure representing OpenGL GPU memory
 *
 *
 * Unfortunately, OpenGL does not expose GPU memory directly to the user, even for mapped-pointers, meaning to make
 * OpenGL memory allocators possible you need to have 1) the start of the mapped pointer, 2) the buffer ID, 3) its size
 * and 4) (optionally) offset for allocations of the same memory region.
 */
Memory :: struct {
	/* The start of the mapped pointer/memory region. */
	mem_start: rawptr,
	/* Offset of this _specific memory slice_ (starting from 0 and up to size). */
	offset: int,
	/* Size of the slice in bytes. */
	size: int,

	/* OpenGL buffer ID. */
	id: u32,
	/* This is a 4-byte structure that contains special information about the memory depending on the buffer type.
	 * This can be modified by the user-end if it aids them. */
	using specific_type_data: struct #raw_union {
		/* Used by 'gpu_extra' to preassign an index to a memory block automatically via the SSBO name. */
		shader_storage: struct { index: i32 },
		/* Blank field for the user. The default value is always assumed to be '-1'. */
		_blank: i32,
	}
}

#assert(size_of(Memory) == size_of(rawptr) + 2 * size_of(int) + 2 * size_of(i32))


/* GPU malloc. */
alloc :: proc(size: int, loc := #caller_location) -> (mem: Memory) {
	if size <= 0 { error(.InvalidArgument, loc); return }
	if !_ensure_features({.BufferStorage, .DirectStateAccess}, loc) { return }

	_validate_swapchain(loc)

	mem.size = size
	mem._blank = -1
	gl.CreateBuffers(1, &mem.id)

	flags: u32 = gl.MAP_WRITE_BIT | gl.MAP_PERSISTENT_BIT | gl.MAP_COHERENT_BIT
	gl.NamedBufferStorage(mem.id, mem.size, nil, flags | gl.DYNAMIC_STORAGE_BIT)
	mem.mem_start = gl.MapNamedBufferRange(mem.id, 0, mem.size, flags)

	return
}

/* GPU memory free. */
free :: proc(mem: Memory, loc := #caller_location) -> bool {
	_ensure_features({.BufferStorage}, loc) or_return
	_validate_buffer(loc, mem, 0, 0, 0, ignore_count = true)

	id := mem.id
	gl.UnmapNamedBuffer(id)
	gl.DeleteBuffers(1, &id)

	return true
}

/* CPU to GPU memory copy. */
copy :: proc(dst: Memory, src: rawptr, size: int, loc := #caller_location) {
	if size > dst.size || dst.offset < 0 { error(.InvalidOffset, loc); return }
	if dst.mem_start == nil { error(.InvalidArgument, loc); return }

	intrinsics.mem_copy(mem_getPointer(dst), src, size)
}

/* Returns the raw pointer representation of the GPU memory. */
mem_getPointer :: #force_inline proc (mem: Memory) -> rawptr {
	return rawptr(cast(uintptr)mem.mem_start + cast(uintptr)mem.offset)
}

/* TODO */
mem_setResourceBinding :: proc(mem: ^Memory, p: ^Pipeline, name: string, loc := #caller_location) -> bool {
	i := pipeline_findResourceBinding(p, name, loc)
	if i == -1 { return false }

	mem.shader_storage.index = i
	return true
}

import "base:intrinsics"
import gl "vendor:OpenGL"