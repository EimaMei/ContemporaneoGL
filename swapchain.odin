package ContemporaneoGL

/* TODO */
Swapchain_Description :: struct {
	window: rawptr,
	present_mode: Present_Mode,
	is_doublebuffered: bool
}

/* TODO */
Present_Mode :: enum {
	Immediate,
	VSync,
	Adaptive_VSync,
}

/* TODO */
Swapchain :: struct {
	/* Allocator used to allocate the structure. */
	alloc: runtime.Allocator,

	/* A dummy VAO is required for OpenGL 3.0+ per window. */
	dummy_vao: u32,
	/* Current shader program. */
	current_pipeline: ^Pipeline,
	/* Current IBO/DIC buffer (SSBO is useless). */
	current_buffer: [_BindType]u32,

	/* TODO */
	using desc: Swapchain_Description
}


createSwapchain :: proc(desc: Swapchain_Description, alloc := context.allocator, loc := #caller_location) -> (s: ^Swapchain) {
	if !_ensure_features({.DirectStateAccess}, loc) { return }

	s = _allocate_object(Swapchain, alloc, loc)
	if s == nil { return }

	s.alloc = alloc
	s.desc = desc

	ctx.make_current_window(s.desc.window)
	defer if ctx.current_swapchain != nil {
		ctx.make_current_window(ctx.current_swapchain.window)
	}
	else {
		ctx.current_swapchain = s
	}

	gl.CreateVertexArrays(1, &s.dummy_vao)
	gl.BindVertexArray(s.dummy_vao)

	return
}

destroySwapchain :: proc(s: ^Swapchain, loc := #caller_location) {
	assert(s != nil, loc = loc)
	defer runtime.free(s, s.alloc)
	defer gl.DeleteVertexArrays(1, &s.dummy_vao)
}

/* TODO */
swapchainSet :: proc(s: ^Swapchain, loc := #caller_location) {
	assert(s != nil, loc = loc)
	if ctx.current_swapchain != s {
		ctx.current_swapchain = s
		ctx.make_current_window(s.window)
	}
}

import "base:runtime"
import gl "vendor:OpenGL"