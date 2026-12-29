package ContemporaneoGL


Framebuffer :: struct {
	id: u32
}

createFrameBuffer :: proc(loc := #caller_location) -> (fb: Framebuffer, is_ok: bool) {
	_ensure_features({.DirectStateAccess}, loc) or_return
	gl.CreateFramebuffers(1, &fb.id)
	return
}

destroyFramebuffer :: proc(fb: Framebuffer) {
	id := fb.id
	gl.DeleteFramebuffers(1, &id)
}

framebuffer_attachTexture :: proc(fb: ^Framebuffer, tex: Texture, loc := #caller_location) -> bool {
	_ensure_features({.DirectStateAccess}, loc) or_return

	if tex.usage != .ColorAttachment && tex.usage != .DepthStencilAttachment {
		error(.InvalidTexture, loc = loc)
		return false
	}

	attachment: u32 = gl.COLOR_ATTACHMENT0 if tex.usage == .ColorAttachment else gl.DEPTH_STENCIL_ATTACHMENT
	gl.NamedFramebufferTexture(fb.id, attachment, tex.id, 0)

	return true
}

import gl "vendor:OpenGL"