package ContemporaneoGL


Framebuffer :: struct {
	id: u32
}

createFrameBuffer :: proc() -> (fb: Framebuffer) {
	gl.CreateFramebuffers(1, &fb.id)
	return
}

framebuffer_attachTexture :: proc(fb: Framebuffer, tex: Texture, loc := #caller_location) {
	if .DirectStateAccess not_in ctx.features {
		error(.Unsupported, loc = loc)
		return
	}

	if tex.usage != .ColorAttachment && tex.usage != .DepthStencilAttachment {
		error(.InvalidTexture, loc = loc)
		return
	}

	attachment: u32 = gl.COLOR_ATTACHMENT0 if tex.usage == .ColorAttachment else gl.DEPTH_STENCIL_ATTACHMENT
	gl.NamedFramebufferTexture(fb.id, attachment, tex.id, 0)
}

setWindowFramebuffer :: proc(window: rawptr) -> (res: Framebuffer) {
	if window == ctx.current_window { return }
	ctx.current_window = window
	ctx.make_current_window(ctx.current_window)
	return
}


import gl "vendor:OpenGL"