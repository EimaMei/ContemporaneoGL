package main

import gpu "../../../ContemporaneoGL"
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


	mem_vertices := gpu.alloc(len(vertices) * size_of(vertices[0]))
	defer gpu.free(mem_vertices)

	mem_indices := gpu.alloc(len(indices) * size_of(indices[0]))
	defer gpu.free(mem_indices)

	gpu.copy(mem_vertices, raw_data(vertices), len(vertices) * size_of(vertices[0]))
	gpu.copy(mem_indices, raw_data(indices), len(indices) * size_of(indices[0]))

	gpu.mem_setResourceBinding(&mem_vertices, pipeline, "Vertices")

	data, width, height := helper.load_image(#load("resources:freedom.png"))
	defer helper.free_image(data)

	desc_tex: gpu.Texture_Description
	gpu.Texture_Description_default(
		&desc_tex,
		dimensions = {width, height, 0},
		format = .sRGBA8_UnsignedNormalized,
	)

	tex := gpu.createTexture(desc_tex)
	defer gpu.destroyTexture(tex)
	gpu.copyToTexture(tex, data, size = {width, height, 0})

	mem_textures := gpu.alloc(1 * size_of(gpu.TextureDescriptor))
	defer gpu.free(mem_textures)

	gpu.copy(mem_textures, &tex.descriptor, size_of(tex.descriptor))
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