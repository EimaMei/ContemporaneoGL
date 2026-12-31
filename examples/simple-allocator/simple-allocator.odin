/* 

simple-allocator.odin


This is the exact same example as 'textures.odin' except it briefly showcases basic allocator memory-manegemnt on CGL
using the 'extra' procedures from gpu_extras. It perfectly demonstrates how you only truly need *one* allocated buffer
to manage any kind of memory on OpenGL.

*/

package main

import "core:log"
import gpu "../../ContemporaneoGL"
import gpu_extra "../../ContemporaneoGL/extras"

import RGFW "resources:RGFW"
import helper "resources:helper"

main :: proc() {
	context.logger = log.create_console_logger()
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

	data, width, height := helper.load_image(#load("resources:freedom.png"))
	defer helper.free_image(data)

	desc_tex: gpu.Texture_Description
	gpu.Texture_Description_default(
		&desc_tex,
		dimensions = {width, height, 0},
		format = .RGBA8_UnsignedNormalized,
	)

	tex := gpu.createTexture(desc_tex)
	defer gpu.destroyTexture(tex)
	gpu.copyToTexture(tex, data, size = {width, height, 0})


	/* TODO */
	alloc: gpu_extra.Allocator
	gpu_extra.allocator_make(&alloc, 1024)
	defer gpu_extra.allocator_delete(alloc)

	/* TODO */
	mem_textures := gpu_extra.alloc(&alloc, 1 * size_of(gpu.TextureDescriptor))
	/* TODO */
	mem_indices := gpu_extra.make(&alloc, []u8, len(indices))
	/* TODO */
	mem_vertices := gpu_extra.make_clone(&alloc, vertices)

	gpu.copy(mem_indices, raw_data(indices), len(indices) * size_of(indices[0]))
	gpu.copy(mem_textures, &tex.handle, size_of(tex.handle))
	
	gpu.mem_setResourceBinding(&mem_vertices, pipeline, "Vertices")
	gpu.mem_setResourceBinding(&mem_textures, pipeline, "Textures")

	gpu.setPipeline(pipeline)
	gpu.bindMemory(mem_vertices)
	gpu.bindMemory(mem_textures)

	for !RGFW.window_shouldClose(win) {
		RGFW.pollEvents()

		desc_render_target: gpu.RenderTarget_Description
		gpu.RenderTarget_Description_defaultColor(&desc_render_target, color = {0.2, 0.3, 0.3, 1})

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