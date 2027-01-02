/* 

allocator.odin


This is similar to the example 'textures.odin' except it uses two textures and briefly showcases how memory-management
can be done in CGL using the procedures from gpu_extra. It perfectly demonstrates how you truly need only one allocated
buffer to manage any kind of memory on OpenGL.

*/

package main

import gpu "../../../ContemporaneoGL"
import gpu_extra "../../../ContemporaneoGL/extras"

import RGFW "resources:RGFW"
import helper "resources:helper"

main :: proc() {
	win := window_init_RGFW()
	defer window_destroy_RGFW(win)

	desc: gpu.Context_Description
	gpu.Context_Description_default(&desc, context_proc = helper.OpenGL_ContextProcedure_RGFW)
	gpu.createContext(desc)

	ensure(gpu.context_hasFeature(.BindlessTextures), "This example will not work as the GPU does not have bindless textures.")

	desc_swapchain: gpu.Swapchain_Description
	gpu.Swapchain_Description_default(&desc_swapchain, win)

	swapchain := gpu.createSwapchain(desc_swapchain)
	defer gpu.destroySwapchain(swapchain)

	pipeline_desc: gpu.Rasterizer_Description
	gpu.Rasterizer_Description_default(&pipeline_desc)

	pipeline := gpu.createPipeline(#load("shader_vertex.glsl"), #load("shader_pixel.glsl"), pipeline_desc)
	defer gpu.destroyPipeline(pipeline)

	tex_1: gpu.Texture; {
		data, width, height := helper.load_image(#load("resources:freedom.png"))
		defer helper.free_image(data)
		
		desc_tex: gpu.Texture_Description
		gpu.Texture_Description_default(
			&desc_tex,
			dimensions = {width, height, 0},
			format = .sRGBA8_UnsignedNormalized,
		)
		
		tex_1 = gpu.createTexture(desc_tex)
		gpu.copyToTexture(tex_1, data, size = {width, height, 0})
	}
	defer gpu.destroyTexture(tex_1)

	tex_2: gpu.Texture; {
		data, width, height := helper.load_image(#load("resources:school_of_athens.png"))
		defer helper.free_image(data)
		
		desc_tex: gpu.Texture_Description
		gpu.Texture_Description_default(
			&desc_tex,
			dimensions = {width, height, 0},
			format = .sRGBA8_UnsignedNormalized,
		)
		
		tex_2 = gpu.createTexture(desc_tex)
		gpu.copyToTexture(tex_2, data, size = {width, height, 0})
	}
	defer gpu.destroyTexture(tex_2)

	/* The basic idea behind 'gpu_extra.Allocator' is identical to that of an arena allocator. A large buffer is allocated
	 * once, then every subsequent allocation only occupies the next adjacent region from that buffer instead of "the GPU's
	 * heap". As a result, you don't have to (and for that matter, cannot) free each individual object, only the allocator
	 * itself.
	 * 
	 * Furthermore, you can allocate any kind of memory and use it anywhere. There is no forced OpenGL segregation where
	 * VBOs and EBOs and uniforms or whatever must be seperated - all of the above can reside in the same buffer without
	 * issues. */
	alloc: gpu_extra.Allocator
	gpu_extra.allocator_make(&alloc, 1024)
	defer gpu_extra.allocator_delete(alloc)

	/* The same as 'gpu.alloc' except it doesn't create a separate OpenglGL buffer, meaning no 'gpu.free'. */
	mem_textures := gpu_extra.alloc(&alloc, 2 * size_of(gpu.TextureDescriptor))
	/* Similar to Odin's 'make_slice', functionally it's just syntax sugar. */
	mem_indices := gpu_extra.make(&alloc, []u8, len(indices))
	/* This is equivalent to sequentally calling 'gpu_extra.make' and 'gpu.copy'. Note that if memory cannot be allocated,
	 * the procedure _does not_ copy the contents of the slice into an empty buffer (for obvious reasons). */
	mem_vertices := gpu_extra.make_clone(&alloc, vertices)

	/* Equivalent to 'gpu.copy'. */
	gpu_extra.copy(mem_indices, raw_data(indices), len(indices) * size_of(indices[0]))

	/* Syntax sugar to make copying odin slices into memory considerably easier. */
	handles := []gpu.TextureDescriptor{tex_1.descriptor, tex_2.descriptor}
	gpu_extra.copy(mem_textures, handles)
	
	gpu.mem_setResourceBinding(&mem_vertices, pipeline, "Vertices")
	gpu.mem_setResourceBinding(&mem_textures, pipeline, "Textures")

	gpu.setPipeline(pipeline)
	gpu.bindMemory(mem_vertices)
	gpu.bindMemory(mem_textures)

	for !RGFW.window_shouldClose(win) {
		RGFW.pollEvents()

		desc_render_target: gpu.RenderTarget_Description
		gpu.RenderTarget_Description_defaultColor(&desc_render_target, color = {0.033, 0.073, 0.073, 1})

		desc_render_pass: gpu.RenderPass_Description
		gpu.RenderPass_Description_default(&desc_render_pass, target_color = {desc_render_target})

		gpu.beginRenderPass(desc_render_pass); {
			defer gpu.endRenderPass()

			gpu.drawIndexed(.Unsigned_8bit, mem_indices, len(indices))
		}

		gpu.swapchainPresent()
	}
}

Vertex :: struct {
	pos: [3]f32,
	_: f32,

	color: [4]f32,

	tex_coords: [2]f32,
	_: [2]f32
}

vertices := []Vertex{
	{pos = { 0.5,  0.5, 0.0}, color = 1, tex_coords = {1, 1}},
	{pos = { 0.5, -0.5, 0.0}, color = 1, tex_coords = {1, 0}},
	{pos = {-0.5, -0.5, 0.0}, color = 1, tex_coords = {0, 0}},
	{pos = {-0.5,  0.5, 0.0}, color = 1, tex_coords = {0, 1}}
}

indices := []u8{ 0, 1, 3,  1, 2, 3 }

window_init_RGFW :: proc() -> (win: ^RGFW.window) {
	RGFW.init("CGL", {.OpenGL})

	hints := RGFW.getGlobalHints_OpenGL()
	hints.major = 4
	hints.minor = 5

	win = RGFW.createWindow("Freedom", 0, 0, 1280, 720, {.Center, .OpenGL})
	ensure(win != nil)

	RGFW.window_setExitKey(win, .Escape)
	return
}

window_destroy_RGFW :: proc(win: ^RGFW.window) {
	defer RGFW.deinit()
	defer RGFW.window_close(win)
}