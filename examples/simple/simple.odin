package main

import gpu "../../ContemporaneoGL"
import RGFW "../RGFW"

main :: proc() {
	/* CGL is not responsible for the creation and management of windows, nor is it responsible for creating the OpenGL
	 * context. */
	win := window_init_RGFW()
	defer window_destroy_RGFW(win)

	/* Describe how CGL context shall be made. See the type's documentation for further information. */
	desc := gpu.Context_Description{
		// These two procedures are mandatory to run CGL.
		get_proc_address = window_getProcessAddress_OpenGL,
		make_current_window = window_makeCurrentWindow_OpenGL,

		// If you want full debug capabilities, you can use 'gpu.Context_FlagsDebug'. Note that it might affect performance.
		flags = {},
		/* It's recommended that for errors and warnings you set any kind of valid logger beforehand as by default Odin doesn't
		 * create one. */
		logger = context.logger,

		opengl_features_to_exclude = {}
	}

	/* Create the context. This has to be called once. */
	gpu.createContext(desc)

	/* TODO */
	desc_swapchain: gpu.Swapchain_Description
	desc_swapchain.window = win

	swapchain := gpu.createSwapchain(desc_swapchain)
	defer gpu.destroySwapchain(swapchain)

	pipeline_desc: gpu.Rasterizer_Description
	gpu.Rasterizer_Description_default(&pipeline_desc)

	pipeline := gpu.createPipeline(#load("shader_vertex.glsl"), #load("shader_pixel.glsl"), pipeline_desc)
	defer gpu.destroyPipeline(pipeline)

	/* To utilize this library (and modern GPU programming in general), you have to be aware of how std430 alignment works.
	 * Very often bugs appear due to a mistmatch between an Odin struct and a Shader struct. */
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

	mem_vertices := gpu.alloc(len(vertices) * size_of(vertices[0]))
	defer gpu.free(mem_vertices)

	mem_indices := gpu.alloc(len(indices) * size_of(indices[0]))
	defer gpu.free(mem_indices)

	gpu.copy(mem_vertices, raw_data(vertices), len(vertices) * size_of(vertices[0]))
	gpu.copy(mem_indices, raw_data(indices), len(indices) * size_of(indices[0]))

	/* For regular memory that isn't IBO or DIC, you have to bind it to a specific 'resource binding' because OpenGL.
	 * Provided below are 3 ways of doing that exactly: the first two rely on the 'layout name', whereas the last one
	 * is-as low-level as you can get since you have to manually provide the binding slot. For ease of use, the 1st method
	 * is most recommended, though be aware that resource bindings are mutually shared between however many pipelines
	 * (OpenGL programs) there are. For example, if you have multiple vertex shaders and you bind 'mem_vertices' to slot 0,
	 * all shaders will use 'mem_vertices' irrespective if the layout names are the same or not.
	 */
	gpu.bindMemory(mem_vertices, pipeline, "Vertices")
	// OR
	// gpu._bindShaderStorage(mem_vertices, gpu.getStorageBufferBinding(pipeline, "Vertices"))
	// OR
	// gpu._bindShaderStorage(mem_vertices, 0)

	/* TODO */
	cmd: gpu.CommandContext
	gpu.CommandBuffer_init(&cmd)

	for !RGFW.window_shouldClose(win) {
		RGFW.pollEvents()

		/* TODO */
		desc_render_target: gpu.RenderTarget_Description
		gpu.RenderTarget_Description_defaultColor(&desc_render_target, {0.2, 0.3, 0.3, 1})
		desc_render_target.load_operation = .Clear

		/* TODO */
		desc_render_pass: gpu.RenderPass_Description
		gpu.RenderPass_Description_default(&desc_render_pass)
		desc_render_pass.target_color = {desc_render_target}

		RGFW.window_getSize(win, &desc_render_pass.viewport.z, &desc_render_pass.viewport.w)

		/* TODO */
		gpu.beginRenderPass(&cmd, desc_render_pass); {
			defer gpu.endRenderPass(&cmd)

			gpu.setPipeline(pipeline)
			gpu.drawIndexed(.Unsigned_8bit, mem_indices, len(indices))
		}

		RGFW.window_swapBuffers_OpenGL(win)
	}
}


window_init_RGFW :: proc() -> (win: ^RGFW.window) {
	RGFW.init("LearnOpenGL", {.OpenGL})

	/* OpenGL 4.5 is the minimum version that's supported on CGL, therefore we specify that instead of 3.3 (3.3 is not
	 * "modern" OpenGL). */
	hints := RGFW.getGlobalHints_OpenGL()
	hints.major = 4
	hints.minor = 5
	RGFW.setGlobalHints_OpenGL(hints)

	win = RGFW.createWindow("LearnOpenGL", 0, 0, 800, 600, {.Center, .OpenGL})
	ensure(win != nil)

	RGFW.window_setExitKey(win, .Escape)
	return
}

window_destroy_RGFW :: proc(win: ^RGFW.window) {
	defer RGFW.deinit()
	defer RGFW.window_close(win)
}

window_getProcessAddress_OpenGL :: proc (name: cstring) -> rawptr {
	return RGFW.getProcAddress_OpenGL(name)
}

window_makeCurrentWindow_OpenGL :: proc (win: rawptr) {
	RGFW.window_makeCurrentWindow_OpenGL(cast(^RGFW.window)win)
}