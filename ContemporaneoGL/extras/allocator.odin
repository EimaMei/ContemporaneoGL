package ContemporaneoGL_extra


/* TODO */
Allocator :: struct {
	backing: gpu.Memory,
	using _arena: mem.Arena
}

allocator_make :: proc(out: ^Allocator, capacity: int, loc := #caller_location) {
	out.backing = gpu.alloc(capacity, loc)
	mem.arena_init(&out._arena, slice.from_ptr(cast(^u8)gpu.mem_getPointer(out.backing), out.backing.size))
}

allocator_delete :: proc(out: Allocator, loc := #caller_location) {
	gpu.free(out.backing, loc)
}


/* TODO */
alloc :: proc(
	allocator: ^Allocator,
	#any_int size: int,
	alignment := mem.DEFAULT_ALIGNMENT,
	loc := #caller_location
) -> (res: gpu.Memory, err: mem.Allocator_Error) #optional_allocator_error {
	old_offset := mem.align_forward_int(allocator.offset, gpu.ctx.info.alignment)

	data: []byte
	data = mem.arena_alloc_bytes_non_zeroed(&allocator._arena, size, alignment, loc) or_return

	res = allocator.backing
	res.offset = old_offset
	res.size = size

	return
}

/* TODO */
make:: proc(
	allocator: ^Allocator,
	$T: typeid/[]$E,
	#any_int len: int,
	alignment := mem.DEFAULT_ALIGNMENT,
	loc := #caller_location
) -> (gpu.Memory, mem.Allocator_Error) #optional_allocator_error {
	return alloc(allocator, len * size_of(E), alignment, loc)
}

/* TODO */
make_clone :: proc(
	allocator: ^Allocator,
	slice: []$E,
	alignment := mem.DEFAULT_ALIGNMENT,
	loc := #caller_location
) -> (res: gpu.Memory, err: mem.Allocator_Error) #optional_allocator_error {
	res, err = make(allocator, type_of(slice), len(slice), alignment, loc)
	if err != {} { return }

	gpu.copy(res, &slice[0], len(slice) * size_of(slice[0]), loc)
	return
}


import gpu ".."
import "core:slice"
import "core:mem"