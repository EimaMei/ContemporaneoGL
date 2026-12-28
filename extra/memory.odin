package ContemporaneoGL_extra

/* Typed GPU memory. */
Memory :: struct($T: typeid) {using base: gpu.Memory }

copy :: proc {
	gpu.copy,
	copy_slice
}

/* GPU equivalent to 'runtime.copy_slice' */
copy_slice :: proc(dst: Memory($E), src: $T/[]E, loc := #caller_location) -> (copied: int) {
	copied = min(dst.size / size_of(E), len(src))
	copy(dst, raw_data(src), copied * size_of(E), loc)
	return
}


mem_getPointer :: proc {
	gpu.mem_getPointer,
	mem_getPointer_typed
}

mem_getPointer_typed :: #force_inline proc "contextless" (mem: Memory($T)) -> ^T {
	return cast(^T)mem_getPointer(mem.base)
}

mem_getMultiPointer :: #force_inline proc "contextless" (mem: Memory($T)) -> [^]T {
	return cast([^]T)mem_getPointer(mem)
}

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
	res.size   -= (high - low) * size_of(T)
	return
}

import gpu ".."