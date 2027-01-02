package ContemporaneoGL_extra


/* TODO */
Allocator :: struct {
	backing: gpu.Memory
}

DEFAULT_ALIGNMENT :: runtime.DEFAULT_ALIGNMENT


allocator_make :: proc(out: ^Allocator, capacity: int, loc := #caller_location) {
	out.backing = gpu.alloc(capacity, loc)
}

allocator_delete :: proc(out: Allocator, loc := #caller_location) {
	gpu.free(out.backing, loc)
}


/* TODO */
alloc :: proc(
	a: ^Allocator,
	#any_int size: int,
	alignment := DEFAULT_ALIGNMENT,
	loc := #caller_location
) -> (res: gpu.Memory) {
	assert(a != nil, loc = loc)

	// NOTE(EimaMei): Taken & modified from core:mem/allocators.odin
	ptr := runtime.align_forward_int(a.backing.offset, max(gpu.ctx.info.alignment, alignment))
	padding := ptr - a.backing.offset
	available := a.backing.size - a.backing.offset
	if padding < 0 || padding > available || size > available - padding {
		gpu.error(.OutOfMemory, loc)
		return
	}

	res = a.backing
	res.offset = ptr
	res.size = size

	a.backing.offset += size + padding
	return
}

free_all :: proc(a: ^Allocator, loc := #caller_location) {
	assert(a != nil, loc = loc)
	a.backing.offset = 0
}


/* TODO */
new :: proc(
	allocator: ^Allocator,
	$T: typeid,
	alignment := DEFAULT_ALIGNMENT,
	loc := #caller_location
) -> Memory(T) {
	return {alloc(allocator, size_of(T), alignment, loc)}
}

/* TODO */
new_clone :: proc(
	allocator: ^Allocator,
	T: $E,
	alignment := DEFAULT_ALIGNMENT,
	loc := #caller_location
) -> (res: Memory(E)) {
	res._d = new(allocator, E, alignment, loc)
	if res.mem_start == nil { return }

	T := T
	gpu.copy(res, &T, size_of(T), loc)
	return
}


/* TODO */
make:: proc(
	allocator: ^Allocator,
	$T: typeid/[]$E,
	#any_int len: int,
	alignment := DEFAULT_ALIGNMENT,
	loc := #caller_location
) -> Memory(E) {
	return {alloc(allocator, len * size_of(E), alignment, loc)}
}

/* TODO */
make_clone :: proc(
	allocator: ^Allocator,
	slice: []$E,
	alignment := DEFAULT_ALIGNMENT,
	loc := #caller_location
) -> (res: Memory(E)) {
	res._d = make(allocator, type_of(slice), len(slice), alignment, loc)
	if res.mem_start == nil { return }

	gpu.copy(res, &slice[0], len(slice) * size_of(slice[0]), loc)
	return
}


import gpu ".."
import "base:runtime"