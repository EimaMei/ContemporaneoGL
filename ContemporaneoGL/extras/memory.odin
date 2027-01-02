package ContemporaneoGL_extra

/* TODO */
Memory :: struct ($T: typeid) { using _d: gpu.Memory }


/* TODO */
mem_getPointer :: proc {
	gpu.mem_getPointer,
	mem_getPointer_typed
}

mem_getPointer_typed :: #force_inline proc (mem: Memory($T)) -> ^T {
	return cast(^T)mem_getPointer(mem._d)
}

mem_getMultiPointer :: #force_inline proc (mem: Memory($T)) -> [^]T {
	return cast([^]T)mem_getPointer(mem)
}

mem_getSlice :: #force_inline proc (mem: Memory($T)) -> []T {
    assert(mem.size % size_of(T) == 0)

	x: runtime.Raw_Slice
    x.data = mem_getPointer(mem)
    x.len = mem.size / size_of(T)

    return transmute([]T)x
}


/* TODO */
copy :: proc {
	gpu.copy,
	copy_slice,
	copy_single,
}

/* GPU equivalent to 'runtime.copy_slice' */
copy_slice :: proc(dst: gpu.Memory, src: $T/[]$E, loc := #caller_location) -> (copied: int) {
	copied = min(dst.size / size_of(E), len(src))
	copy(dst, raw_data(src), copied * size_of(E), loc)
	return
}

/* TODO */
copy_single :: proc(dst: gpu.Memory, src: $T, loc := #caller_location) -> (copied: int) {
	copied = min(dst.size / size_of(T), 1)
	src := src
	copy(dst, &src, copied * size_of(T), loc)
	return
}


/* TODO */
slice :: proc {
	slice_low,
	slice_low_high,
}

slice_low :: #force_inline proc (arr: Memory($T), low: int = 0) -> (res: Memory(T)) {
	res = arr
	amount := low * size_of(T)
	res.offset += amount
	res.size   -= amount
	return
}

slice_low_high :: #force_inline proc (arr: Memory($T), low, high: int) -> (res: Memory(T)) {
	res = arr
	res.offset += low * size_of(T)
	res.size    = (high - low) * size_of(T)
	return
}

import gpu ".."
@(require) import "base:runtime"