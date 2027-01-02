/*

multiple-windows.odin


This example showcases how you can do rendering on multiple, seperate windows. Please beware that if you choose to use
a different windowing library other than RGFW, make sure it supports shared context, as otherwise CGL won't be able to
support this functionality.

*/

package main

import gpu "../../../ContemporaneoGL"
import RGFW "resources:RGFW"
import helper "resources:helper"


main :: proc() {
	RGFW.init("RGFW Example", {.OpenGL})
	defer RGFW.deinit()

	hints := RGFW.getGlobalHints_OpenGL()
	hints.major = 4
	hints.minor = 5
	hints.samples = 4

	window1 := window_init_RGFW("Window 1", 500, 500)
	defer RGFW.window_close(window1)

	/* TODO | mention the error if this is commented out. */
	hints.share = RGFW.window_getContext_OpenGL(window1)

	window2 := window_init_RGFW("Window 2", 200, 200)
	defer RGFW.window_close(window2)

	desc: gpu.Context_Description
	gpu.Context_Description_default(&desc, context_proc = helper.OpenGL_ContextProcedure_RGFW)
	gpu.createContext(desc)

	desc_swapchain: gpu.Swapchain_Description
	gpu.Swapchain_Description_default(&desc_swapchain, window1)

	s1 := gpu.createSwapchain(desc_swapchain)
	defer gpu.destroySwapchain(s1)

	/* We can make the smaller window use linear RGB for some variety. */
	gpu.Swapchain_Description_default(&desc_swapchain, window2, format = .SDR_Linear)

	s2 := gpu.createSwapchain(desc_swapchain)
	defer gpu.destroySwapchain(s2)

	pipeline_desc: gpu.Rasterizer_Description
	gpu.Rasterizer_Description_default(&pipeline_desc, sample_count = 4)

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

	/* We call 'mem_setResourceBinding' once before runtime as it removes the need to fetch the resource binding (which is
	 * always 0) each time we bind the memory. */
	gpu.mem_setResourceBinding(&mem_vertices, pipeline, "Vertices")

	swap_i: int
	swapchains := [?]^gpu.Swapchain{s1, s2}

	for !RGFW.window_shouldClose(window1) && !RGFW.window_shouldClose(window2) {
		RGFW.pollEvents()

		desc_render_target: gpu.RenderTarget_Description
		gpu.RenderTarget_Description_defaultColor(&desc_render_target)

		desc_render_pass: gpu.RenderPass_Description
		gpu.RenderPass_Description_default(&desc_render_pass, target_color = {desc_render_target})

		RGFW.window_getSize(
			window1 if swap_i == 0 else window2, &desc_render_pass.viewport.z, &desc_render_pass.viewport.w,
		)

		gpu.swapchainSet(swapchains[swap_i])
		defer {
			gpu.swapchainPresent()
			swap_i += 1
			swap_i %= len(swapchains)
		}

		gpu.beginRenderPass(desc_render_pass); {
			defer gpu.endRenderPass()

			gpu.setPipeline(pipeline)
			/* TODO */
			gpu.bindMemory(mem_vertices)

			gpu.drawIndexed(.Unsigned_8bit, mem_indices, len(indices))
		}
	}
}


window_init_RGFW :: proc(title: cstring, width, height: i32) -> (win: ^RGFW.window) {
	win = RGFW.createWindow(title, 0, 0, width, height, {.Center, .OpenGL})
	ensure(win != nil)

	RGFW.window_setExitKey(win, .Escape)
	return
}