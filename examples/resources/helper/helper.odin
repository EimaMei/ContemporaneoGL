package helper


// Implementation of 'OpenGL_ContextProcedure' in RGFW
OpenGL_ContextProcedure_RGFW :: proc(cmd: gpu.OpenGL_ContextProcedure_Command, value: ..gpu.OpenGL_ContextProcedure_Value) -> (res: gpu.OpenGL_ContextProcedure_Value) {
	switch cmd {

	case .GetProcessAddress:
		res.procedure = RGFW.getProcAddress_OpenGL(value[0].name)

	case .MakeCurrentWindow:
		RGFW.window_makeCurrentWindow_OpenGL(cast(^RGFW.window)value[0].window)

	case .window_swapInterval:
		RGFW.window_swapInterval_OpenGL(cast(^RGFW.window)value[0].window, value[1].swap_interval)

	case .window_swapBuffers:
		RGFW.window_swapBuffers_OpenGL(cast(^RGFW.window)value[0].window)

	/* The two commands below are not mandatory for CGL to function, however they aid in debugging and validating specific
	 * edge cases, such as programatically detecting the absence of a shared context. */
	case .GetCurrentContext:
		res.ctx = RGFW.getCurrentContext_OpenGL()

	case .window_getContext:
		res.ctx = RGFW.glContext_getSourceContext(RGFW.window_getContext_OpenGL(cast(^RGFW.window)value[0].window))
	}

	return
}

get_window_size :: proc(win: ^RGFW.window) -> (res: [2]i32) {
	RGFW.window_getSize(win, &res.x, &res.y)
	return
}

load_image :: proc(data: []byte) -> (res: [^]byte, width, height: i32) {
	stbi.set_flip_vertically_on_load(1)
	res = stbi.load_from_memory(raw_data(data), cast(i32)len(data), &width, &height, nil, 4)
	return
}

free_image :: proc(image: [^]byte) {
	stbi.image_free(image)
}

import gpu "../../../ContemporaneoGL"

// For window management + GL context management
import RGFW "resources:RGFW"

// For textures
import stbi "vendor:stb/image"