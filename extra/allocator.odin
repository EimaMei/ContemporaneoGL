package ContemporaneoGL_extra


Allocator :: struct {
	gpu_mem: gpu.Memory,
	backend: mem.Arena,

	pipelines: []gpu.Pipeline,
}

allocator_make :: proc(out: ^Allocator,
                       capacity: int,
                       pipelines: []gpu.Pipeline = nil,
                       loc := #caller_location) {
	assert(capacity > 0)
	out.pipelines = pipelines

	out.gpu_mem = gpu.alloc(capacity, loc = loc)
	mem.arena_init(&out.backend, mem.byte_slice(mem_getPointer(out.gpu_mem), capacity))

	return
}

allocator_destroy :: proc(out: Allocator) {
	gpu.free(out.gpu_mem)
	return
}

allocator_allocBytes :: proc(allocator: ^Allocator, size: int, loc := #caller_location) -> (res: gpu.Memory) {
	data, err := mem.arena_alloc_bytes_non_zeroed(&allocator.backend, size, gpu.ctx.info.alignment)
	assert(err != .Out_Of_Memory, loc = loc)

	res = allocator.gpu_mem
	res.size = len(data)
	res.offset = mem.ptr_sub((^byte)(raw_data(data)), (^byte)(mem_getPointer(allocator.gpu_mem)))

	return
}

allocator_alloc :: proc(allocator: ^Allocator,
                        $T: typeid,
                        count := 1,
                        SSBO_name := string{},
                        loc := #caller_location) -> (res: Memory(T)) {
	res.base = allocator_allocBytes(allocator, count * size_of(T), loc = loc)

	if SSBO_name != {} {
		for pipeline in allocator.pipelines {
			res.shader_storage.index = pipeline_findSssboIndex(pipeline, SSBO_name)
			if res.shader_storage.index != -1 {
				break
			}
		}
	}
	return
}

allocator_freeAll :: proc(allocator: ^Allocator) {
	mem.arena_free_all(&allocator.backend)
}


ShaderAllocator :: struct($ElementType: typeid) {
	gpu_mem: Memory(ElementType),
	backend: mem.Arena,
	MDI_list: ^MDI_List(u8)
}

makeShaderAllocator :: proc {
	makeShaderAllocator_base,
	makeShaderAllocator_MDI,
}

makeShaderAllocator_base :: proc(out: ^ShaderAllocator($ElementType),
                                 allocator: ^Allocator,
                                 name: string,
                                 num_of_elements: int,
                                 loc := #caller_location) {
	out.gpu_mem = allocator_alloc(
		allocator, ElementType, num_of_elements, name, loc
	)
	mem.arena_init(
		&out.backend,
		mem.byte_slice(mem_getPointer(out.gpu_mem), out.gpu_mem.size)
	)
}

makeShaderAllocator_MDI :: proc(out: ^ShaderAllocator($ElementType),
                                allocator: ^Allocator,
                                name: string,
                                num_of_elements: int,
                                dependent_MDI: ^MDI_List($T),
                                loc := #caller_location) {
	makeShaderAllocator(out, allocator, name, num_of_elements, loc)
	out.MDI_list = auto_cast dependent_MDI

	assert(out.MDI_list.allocators_to_reset_count < size_of(out.MDI_list.allocators_to_reset))
	out.MDI_list.allocators_to_reset[out.MDI_list.allocators_to_reset_count] = auto_cast out
	out.MDI_list.allocators_to_reset_count += 1
}

shaderAllocator_append :: proc {
	shaderAllocator_appendElement,
	shaderAllocator_appendArray
}

shaderAllocator_appendElement :: proc(alloc: ^ShaderAllocator($ElementType), loc := #caller_location) -> (element: ^ElementType, index: int) {
	elements, i := shaderAllocator_append(alloc, 1, loc)
	return raw_data(elements), i
}

shaderAllocator_appendArray :: proc(alloc: ^ShaderAllocator($ElementType), count: int, loc := #caller_location) -> (elements: []ElementType, index: int) {
	assert(count > 0, loc = loc)
	index = shaderAllocator_currentOffset(alloc^)

	_, err := mem.arena_alloc_bytes_non_zeroed(
		&alloc.backend, count * size_of(ElementType), 1, loc = loc
	)
	assert(err != .Out_Of_Memory, loc = loc)

	ptr := mem_getMultiPointer(alloc.gpu_mem)
	elements = ptr[index:index+count]
	return
}

shaderAllocator_currentOffset :: #force_inline proc(alloc: ShaderAllocator($ElementType)) -> int {
	return alloc.backend.offset / size_of(ElementType)
}

shaderAllocator_getItem :: #force_inline proc(alloc: ShaderAllocator($ElementType), i: int) -> ^ElementType {
	return &mem_getMultiPointer(alloc.gpu_mem)[i]
}

shaderAllocator_reset :: #force_inline proc(alloc: ^ShaderAllocator($ElementType), next_buffer := 0, og_element_count := 0) {
	alloc.backend.offset = next_buffer * og_element_count * size_of(ElementType)
}

MDI_List :: struct($InstanceType: typeid) {
	buffer_instance: ShaderAllocator(InstanceType),
	buffer_dic: Memory(gpu.DrawIndirectCommand),

	num_cmds, num_buffers: int,
	cur_buffer: int,
	draw_count: int,

	fences: [4]gpu.Fence,

	allocators_to_reset_count: int,
	allocators_to_reset: [4]^ShaderAllocator(u8),
}

mdiList_make :: proc(out: ^MDI_List($InstanceType), allocator: ^Allocator, name: string, num_of_cmds: int, num_of_buffers := 2, loc := #caller_location) {
	makeShaderAllocator(
		&out.buffer_instance, allocator, name, num_of_buffers * num_of_cmds, loc
	)
	out.buffer_dic = allocator_alloc(
		allocator, gpu.DrawIndirectCommand, num_of_buffers * num_of_cmds, {}, loc
	)

	out.num_cmds = num_of_cmds
	out.num_buffers = num_of_buffers
	out.cur_buffer = 0
	out.draw_count = 0
	out.fences = {}

	assert(out.num_buffers <= 4)
}

mdiList_getDrawCount :: #force_inline proc(list: MDI_List($InstanceType)) -> int {
	return list.draw_count
}

mdiList_getCurrentInstance :: #force_inline proc(list: MDI_List($InstanceType)) -> int {
	return shaderAllocator_currentOffset(list.buffer_instance)
}

mdiList_append :: proc(out: ^MDI_List($InstanceType), cmd: gpu.DrawIndirectCommand, loc := #caller_location) -> (instance: ^InstanceType) {
	instance_i: int
	instance, instance_i = shaderAllocator_append(&out.buffer_instance, loc)
	assert(instance_i >= out.cur_buffer * out.num_cmds && instance_i < (out.cur_buffer + 1) * out.num_cmds, loc = loc)

	arr := mem_getMultiPointer(out.buffer_dic)
	arr[out.cur_buffer * out.num_cmds + out.draw_count] = cmd
	out.draw_count += 1

	return
}

mdiList_draw :: proc(cmd: ^gpu.CommandBuffer, IndexType: gpu.IndexType, indices: gpu.Memory, list: ^MDI_List($T)) {
	if fence := list.fences[list.cur_buffer]; fence != {} {
		gpu.fence_wait(fence)
		gpu.destroyFence(fence)
		list.fences[list.cur_buffer] = {}
	}

	bindShaderStorage(list.buffer_instance.gpu_mem)
	gpu.drawIndexedInstancedIndirectMulti(
		cmd, IndexType, indices,
		list.buffer_dic, list.cur_buffer * list.num_cmds, mdiList_getDrawCount(list^)
	)
	
	list.fences[list.cur_buffer] = gpu.createFence()
	list.cur_buffer = (list.cur_buffer + 1) % list.num_buffers
	list.draw_count = 0

	shaderAllocator_reset(&list.buffer_instance, list.cur_buffer, list.num_cmds)
	for &buffer in list.allocators_to_reset[:list.allocators_to_reset_count] {
		shaderAllocator_reset(buffer, list.cur_buffer, len(buffer.backend.data) / list.num_buffers)
	}
}

TextureHeap :: struct {
	backend: Allocator,
	heap: ShaderAllocator(gpu.TextureDescriptor)
}

makeTextureHeap :: proc(out: ^TextureHeap, amount_of_textures: int, binding_location: i32) {
	allocator_make(&out.backend, amount_of_textures * size_of(gpu.TextureDescriptor))

	makeShaderAllocator(&out.heap, &out.backend, "", amount_of_textures)
	out.heap.gpu_mem.shader_storage.index = binding_location

	bindShaderStorage(out.heap.gpu_mem)
}

destroyTextureHeap :: proc(out: TextureHeap) {
	allocator_destroy(out.backend)
}

textureHeap_append :: proc(out: ^TextureHeap, tex: gpu.Texture) -> u32 {
	desc, id := shaderAllocator_append(&out.heap)
	desc.bindless = tex.handle
	return cast(u32)id
}

import gpu ".."

import "core:mem"