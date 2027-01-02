/* 

hello-world.odin


This is the beginner example that explains how to use CGL, what every little procedure and structure does and means, etc.
Other examples will not bother explaining as much as this one. 

*/

package main

import gpu "../../../ContemporaneoGL"

import RGFW "resources:RGFW"
import helper "resources:helper"


main :: proc() {
	/* CGL is not responsible for the creation and management of windows, nor is it responsible for creating the OpenGL
	 * context. */
	win := window_init_RGFW()
	defer window_destroy_RGFW(win)

	/* Describe how CGL context shall be made. See the type's documentation for further information. */
	desc := gpu.Context_Description{
		/* In order to render on screen, CGL requires a procedure which provides basic communication between it and the
		 * owner of the OpenGL context (that being the window). */
		opengl_context_proc = helper.OpenGL_ContextProcedure_RGFW,

		/* If you want full debug capabilities, you can use 'gpu.Context_FlagsDebug'. Note that it might affect performance. */
		flags = {},
		/* It's recommended that for errors and warnings you set any kind of valid logger beforehand as by default Odin doesn't
		 * create one. */
		logger = context.logger,

		/* What OpenGL features to exclude from being used internally. This is mostly useful for testing when targeting
		 * hardware that might not support specific features (most notably .BindlessTextures). By default this should be {}. */
		opengl_features_to_exclude = {}
	}

	/* Create the context. This has to be called once. */
	gpu.createContext(desc)

	/* TODO
	 * VSYNC
	 * SDR */
	desc_swapchain: gpu.Swapchain_Description
	gpu.Swapchain_Description_default(&desc_swapchain, win)

	swapchain := gpu.createSwapchain(desc_swapchain)
	defer gpu.destroySwapchain(swapchain)

	pipeline_desc: gpu.Rasterizer_Description
	gpu.Rasterizer_Description_default(&pipeline_desc)

	pipeline := gpu.createPipeline(#load("shader_vertex.glsl"), #load("shader_pixel.glsl"), pipeline_desc)
	defer gpu.destroyPipeline(pipeline)

	/* To utilize this library (and modern GPU programming in general), you have to be aware of how std430 alignment works.
	 * Very often bugs appear due to a mistmatch between an Odin and Shader struct. */
	Vertex :: struct #align(16) {
		pos: [3]f32,
		// This structure has invisible padding
	}
	vertices := []Vertex{
		{{ 0.5,  0.5, 0.0}},
		{{ 0.5, -0.5, 0.0}},
		{{-0.5, -0.5, 0.0}},
		{{-0.5,  0.5, 0.0}}
	}

	indices := []u8{ 0, 1, 3,  1, 2, 3 }

	/* Instead of creating buffers and calling 'glBufferData', you actually have to allocate an exact amount of memory and
	 * copy into it. If an allocation fails, an empty struct is returned.
	 *
	 * NOTE FOR ODIN USERS: 'gpu.alloc' and other memory-related procedures _do not_ zero the memory by default. */
	mem_vertices := gpu.alloc(len(vertices) * size_of(vertices[0]))
	defer gpu.free(mem_vertices)

	mem_indices := gpu.alloc(len(indices) * size_of(indices[0]))
	defer gpu.free(mem_indices)

	gpu.copy(mem_vertices, raw_data(vertices), len(vertices) * size_of(vertices[0]))
	gpu.copy(mem_indices, raw_data(indices), len(indices) * size_of(indices[0]))

	/* For GPU memory that isn't IBO or DIC, you have to bind it to a specific 'resource binding' in the shader because of
	 * OpenGL regulations. You do this by calling one of the 3 'bindMemory' procedures (below are provided examples on
	 * how to use them). To get a comprehensive understanding on the pros and cons of each version (and why they exist),
	 * check the individual documentation for 'bindMemory_name/index/nothing'.
	 */
	gpu.bindMemory(mem_vertices, pipeline, "Vertices")
	/* Other ways:
		1. gpu.bindMemory(mem_vertices, gpu.pipeline_findResourceBinding(pipeline, "Vertices"))
			* literally same as bindMemory_name

		2. gpu.bindMemory(mem_vertices, 0)
			* '0' because 'layout(std430, binding = 0)'

		3. gpu.mem_setResourceBinding(&mem_vertices, pipeline, "Vertices")
		   gpu.bindMemory(mem_vertices)
			* Sets 'mem.shader_storage_index' to '0', then calls gpu.bindMemory_index(mem, mem.shader_storage_index).
			* This is most useful for memory that retain their resource binding regardless of context (such as, rendering
			  multiple windows with the same resources).
	*/

	for !RGFW.window_shouldClose(win) {
		RGFW.pollEvents()

		/* TODO */
		desc_render_target: gpu.RenderTarget_Description
		gpu.RenderTarget_Description_defaultColor(&desc_render_target, color = {0.033, 0.073, 0.073, 1})

		/* TODO */
		desc_render_pass: gpu.RenderPass_Description
		gpu.RenderPass_Description_default(&desc_render_pass, target_color = {desc_render_target})
		RGFW.window_getSize(win, &desc_render_pass.viewport.z, &desc_render_pass.viewport.w)

		/* TODO */
		gpu.beginRenderPass(desc_render_pass); {
			defer gpu.endRenderPass()

			gpu.setPipeline(pipeline)
			gpu.drawIndexed(.Unsigned_8bit, mem_indices, len(indices))
		}

		/* TODO */
		gpu.swapchainPresent()
	}
}


window_init_RGFW :: proc() -> (win: ^RGFW.window) {
	RGFW.init("LearnOpenGL", {.OpenGL})

	/* OpenGL 4.5 is the minimum version that's supported on CGL, therefore we specify that instead of 3.3 (3.3 is not
	 * "modern" OpenGL). */
	hints := RGFW.getGlobalHints_OpenGL()
	hints.major = 4
	hints.minor = 5

	win = RGFW.createWindow("LearnOpenGL", 0, 0, 800, 600, {.Center, .OpenGL})
	ensure(win != nil)

	RGFW.window_setExitKey(win, .Escape)
	return
}

window_destroy_RGFW :: proc(win: ^RGFW.window) {
	defer RGFW.deinit()
	defer RGFW.window_close(win)
}