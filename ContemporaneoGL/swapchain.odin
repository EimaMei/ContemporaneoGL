package ContemporaneoGL


/* Describes how a swapchain shall be created and behave */
Swapchain_Description :: struct {
	/* The window that the swapchain is attached to. */
	window: rawptr,
	/* See type's documentation. */
	present_mode: PresentMode,
	/* 
	 * TODO
	 * Number of framebuffers that a swapchain contains. 1 and 2 (single and double buffers) counts are supported, 3 if
	 * the OpenGL context supports, any more will assert. */
	is_double_buffered: bool
}

Swapchain_Description_default :: #force_inline proc(out: ^Swapchain_Description,
                                                    window: rawptr,
                                                    present_mode := PresentMode.VSync,
                                                    is_double_buffered := true) {
	out^ = {
		window = window,
		present_mode = present_mode,
		is_double_buffered = is_double_buffered,
	}
}

/* How frames are rendered and shown on screen. */
PresentMode :: enum i32 {
	/* Show frames immediately. */
	Immediate,
	/* Sync the frame rate to the monitor's refresh rate. */
	VSync,
	/* Oscillate between 'Immediate' and 'VSync' mode depending on the frame rate. If it's equal to or higher than the
	 * monitor's refresh rate, use 'Vsync'. If it's lower, use 'Immediate'. */
	Adaptive_VSync,
}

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
	target_color: []RenderTarget_Description,

	using desc: Swapchain_Description
}

createSwapchain :: proc(desc: Swapchain_Description, alloc := context.allocator, loc := #caller_location) -> (s: ^Swapchain) {
	if !_ensure_features({.DirectStateAccess}, loc) { return }
	if desc.window == nil { error(.InvalidArgument, loc); return }

	s = _allocate_object(Swapchain, alloc, loc)
	if s == nil { return }

	s.alloc = alloc
	s.desc = desc

	ctx.opengl_context_proc(.MakeCurrentWindow, {window = s.desc.window})
	defer if ctx.current_swapchain != nil {
		_validate_shared_context(loc, s)
		ctx.opengl_context_proc(.MakeCurrentWindow, {window = ctx.current_swapchain.window})
	}
	else {
		ctx.current_swapchain = s
	}

	gl.CreateVertexArrays(1, &s.dummy_vao)
	gl.BindVertexArray(s.dummy_vao)

	value: i32
	switch desc.present_mode {
	case .Immediate: value = 0
	case .VSync: value = 1
	case .Adaptive_VSync: value = -1
	}

	ctx.opengl_context_proc(.window_swapInterval, {window = s.window}, {swap_interval = value})

	is_double_buffered: bool
	gl.GetBooleanv(gl.DOUBLEBUFFER, &is_double_buffered)

	if is_double_buffered != s.is_double_buffered { error(.SwapchainCreation_WrongBufferCount, loc); destroySwapchain(s, loc); return }

	return
}

destroySwapchain :: proc(s: ^Swapchain, loc := #caller_location) {
	assert(s != nil, loc = loc)
	defer runtime.free(s, s.alloc)
	defer if s.dummy_vao != 0 {
		gl.DeleteVertexArrays(1, &s.dummy_vao)
	}
}

/* TODO */
swapchainSet :: proc(s: ^Swapchain, loc := #caller_location) {
	assert(s != nil, loc = loc)
	if ctx.current_swapchain != s {
		ctx.current_swapchain = s
		ctx.opengl_context_proc(.MakeCurrentWindow, {window = ctx.current_swapchain.window})
		_validate_swapchain(loc)
	}
}

/* TODO */
swapchainPresent :: proc(loc := #caller_location) {
	_validate_swapchain(loc)
	ctx.opengl_context_proc(.window_swapBuffers, {window = ctx.current_swapchain.window})
}

import "base:runtime"
import gl "vendor:OpenGL"