package ContemporaneoGL


/* Describes how a swapchain shall be created and behave */
Swapchain_Description :: struct #all_or_none {
	/* The window that the swapchain is attached to. */
	window: rawptr,
	/* See type's documentation. */
	format: Swapchain_Format,
	/* See type's documentation. */
	present_mode: PresentMode,
	/* Ensure that the swapchain is double buffered. */
	is_double_buffered: bool
}

Swapchain_Description_default :: #force_inline proc(
	out: ^Swapchain_Description,
	window: rawptr,
	format := Swapchain_Format.SDR,
	present_mode := PresentMode.VSync,
	is_double_buffered := true
) {
	out^ = {
		window = window,
		format = format,
		present_mode = present_mode,
		is_double_buffered = is_double_buffered,
	}
}

/* TODO */
Swapchain_Format :: enum i32 {
	/* TODO */
	SDR,
	/* TODO */
	SDR_Linear,
	/* TODO */
	HDR_Extended_Linear,
	/* TODO */
	HDR10_ST2084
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

verify_format:
	{
		r, g, b, a: i32
		type: i32
		gl.GetNamedFramebufferAttachmentParameteriv(0, gl.FRONT, gl.FRAMEBUFFER_ATTACHMENT_RED_SIZE, &r)
		gl.GetNamedFramebufferAttachmentParameteriv(0, gl.FRONT, gl.FRAMEBUFFER_ATTACHMENT_GREEN_SIZE, &g)
		gl.GetNamedFramebufferAttachmentParameteriv(0, gl.FRONT, gl.FRAMEBUFFER_ATTACHMENT_BLUE_SIZE, &b)
		gl.GetNamedFramebufferAttachmentParameteriv(0, gl.FRONT, gl.FRAMEBUFFER_ATTACHMENT_ALPHA_SIZE, &a)

		gl.GetNamedFramebufferAttachmentParameteriv(0, gl.FRONT, gl.FRAMEBUFFER_ATTACHMENT_COMPONENT_TYPE, &type)

		/* NOTE(EimaMei): For some reason 'gl.FRAMEBUFFER_ATTACHMENT_COLOR_ENCODING' simply just... doesn't work properly
		 * for default framebuffers? See 'https://github.com/rust-windowing/glutin/issues/1652' to fathom the insanity.
		 * gl.GetNamedFramebufferAttachmentParameteriv(0, gl.FRONT, gl.FRAMEBUFFER_ATTACHMENT_COLOR_ENCODING, &encoding).
		 *
		 * Because of this, we have to use kinda dumb ways to find an answer of our own. */

		switch desc.format {
		case .SDR, .SDR_Linear:
			if r != 8 || g != 8 || b != 8 || a != 8 {
				error(.SwapchainCreation_WrongColorBitCount, loc)
				destroySwapchain(s, loc)
				return
			}
			if type != gl.UNSIGNED_NORMALIZED {
				error(.SwapchainCreation_WrongColorType, loc)
				destroySwapchain(s, loc)
				return
			}

		case .HDR_Extended_Linear:
			if r != 16 || g != 16 || b != 16 || a != 16 {
				error(.SwapchainCreation_WrongColorBitCount, loc)
				destroySwapchain(s, loc)
				return
			}
			if type != gl.FLOAT {
				error(.SwapchainCreation_WrongColorType, loc)
				destroySwapchain(s, loc)
				return
			}

		case .HDR10_ST2084:
			if r != 10 || g != 10 || b != 10 || a != 2 {
				error(.SwapchainCreation_WrongColorBitCount, loc)
				destroySwapchain(s, loc)
				return
			}
			if type != gl.UNSIGNED_NORMALIZED {
				error(.SwapchainCreation_WrongColorType, loc)
				destroySwapchain(s, loc)
				return
			}
		}

		/* NOTE(EimaMei): Because OpenGL drivers fail at their job, we can manually check if the framebuffer is SRGB or not
		 * by forcefully enabling SRGB, then reading the first pixel as a linear RGBA. Depending on the result we can then
		 * determine if the current surface (SRGB) matches the description, if not try again. If both times this fails it
		 * indicates a context that does not support the encoding. */
		CLR :: 0.214
		pixel: [4]u8

		gl.Enable(gl.FRAMEBUFFER_SRGB)
		gl.ClearColor(CLR, CLR, CLR, 1)

		for i in 0..<2 {
			gl.Clear(gl.COLOR_BUFFER_BIT)
			gl.ReadPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, &pixel[0])

			// NOTE(EimaMei): Surface is sRGB
			if pixel.r == 127 || pixel.r == 128 {
				if desc.format == .SDR || desc.format == .HDR10_ST2084 {
					break verify_format
				}
				gl.Disable(gl.FRAMEBUFFER_SRGB)
			}
			else if pixel.r == 54 || pixel.r == 55 { // NOTE(EimaMei): Surface is RGB
				if desc.format == .SDR_Linear || desc.format == .HDR_Extended_Linear {
					break verify_format
				}
				gl.Disable(gl.FRAMEBUFFER_SRGB)
			}
			else {
				error(.SwapchainCreation_WrongEncoding, loc, "Neither linear, nor sRGB. Who are you?")
			}

		}

		error(.SwapchainCreation_WrongEncoding, loc)
	}

	{
		value: i32
		switch desc.present_mode {
		case .Immediate: value = 0
		case .VSync: value = 1
		case .Adaptive_VSync: value = -1
		}

		ctx.opengl_context_proc(.window_swapInterval, {window = s.window}, {swap_interval = value})
	}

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