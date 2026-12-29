package main

import gpu "../../ContemporaneoGL"
import RGFW "../RGFW"

main :: proc() {
	RGFW.init("RGFW Example", {.OpenGL})
	defer RGFW.deinit()

	hints := RGFW.getGlobalHints_OpenGL()
	hints.major = 4
	hints.minor = 5
	hints.samples = 4

	window1 := window_init_RGFW("Window 1", 500, 500)
	defer RGFW.window_close(window1)

	hints.share = RGFW.window_getContext_OpenGL(window1)

	window2 := window_init_RGFW("Window 2", 200, 200)
	defer RGFW.window_close(window2)

	desc := gpu.Context_Description{
		get_proc_address = window_getProcessAddress_OpenGL,
		make_current_window = window_makeCurrentWindow_OpenGL,

		flags = gpu.Context_FlagsDebug,
		logger = context.logger,

		opengl_features_to_exclude = {},
	}

	gpu.createContext(desc)

	desc_swapchain: gpu.Swapchain_Description
	desc_swapchain.window = window1

	s1 := gpu.createSwapchain(desc_swapchain)
	defer gpu.destroySwapchain(s1)
	
	desc_swapchain.window = window2
	s2 := gpu.createSwapchain(desc_swapchain)
	defer gpu.destroySwapchain(s2)

	pipeline_desc: gpu.Rasterizer_Description
	gpu.Rasterizer_Description_default(&pipeline_desc)
	pipeline_desc.sample_count = 4

	pipeline := gpu.createPipeline(#load("shader_vertex.glsl"), #load("shader_pixel.glsl"), pipeline_desc)
	defer gpu.destroyPipeline(pipeline)

	Vertex :: struct #align(16) {
		pos: [3]f32,
		_: f32, // Padding here due to std430.
		color: [4]f32,
	}

	vertices := []Vertex{
		{{-0.6, -0.75, 0.0}, {}, {1, 0, 0, 1}},
		{{ 0.6, -0.75, 0.0}, {}, {0, 1, 0, 1}},
		{{ 0.0,  0.75, 0.0}, {}, {0, 0, 1, 1}},
	}

	indices := []u8{0, 1, 2}

	mem_vertices := gpu.alloc(len(vertices) * size_of(vertices[0]))
	defer gpu.free(mem_vertices)

	mem_indices := gpu.alloc(len(indices) * size_of(indices[0]))
	defer gpu.free(mem_indices)

	gpu.copy(mem_vertices, raw_data(vertices), len(vertices) * size_of(vertices[0]))
	gpu.copy(mem_indices, raw_data(indices), len(indices) * size_of(indices[0]))

	cmd: gpu.CommandContext
	gpu.CommandBuffer_init(&cmd)

	swap_i: int
	swapchains := [?]^gpu.Swapchain{s1, s2}

	for !RGFW.window_shouldClose(window1) && !RGFW.window_shouldClose(window2) {
		RGFW.pollEvents()

		desc_render_target: gpu.RenderTarget_Description
		gpu.RenderTarget_Description_defaultColor(&desc_render_target, 1)
		desc_render_target.load_operation = .Clear

		desc_render_pass: gpu.RenderPass_Description
		gpu.RenderPass_Description_default(&desc_render_pass)
		desc_render_pass.target_color = {desc_render_target}

		RGFW.window_getSize(
			window1 if swap_i == 0 else window2,
			&desc_render_pass.viewport.z, &desc_render_pass.viewport.w,
		)

		gpu.swapchainSet(swapchains[swap_i])
		defer {
			swap_i += 1
			swap_i %= len(swapchains)
		}

		gpu.beginRenderPass(&cmd, desc_render_pass); {
			defer gpu.endRenderPass(&cmd)

			gpu.setPipeline(pipeline)
			/* TODO */
			gpu.bindMemory(mem_vertices, pipeline, "Vertices")

			gpu.drawIndexed(.Unsigned_8bit, mem_indices, len(indices))
		}

		RGFW.window_swapBuffers_OpenGL(window1 if swap_i == 0 else window2)
	}
}


window_init_RGFW :: proc(title: cstring, width, height: i32) -> (win: ^RGFW.window) {
	win = RGFW.createWindow(title, 0, 0, width, height, {.Center, .OpenGL})
	ensure(win != nil)

	RGFW.window_setExitKey(win, .Escape)
	return
}


window_getProcessAddress_OpenGL :: proc(name: cstring) -> rawptr {
	return RGFW.getProcAddress_OpenGL(name)
}

window_makeCurrentWindow_OpenGL :: proc(win: rawptr) {
	RGFW.window_makeCurrentContext_OpenGL(cast(^RGFW.window)win)
}