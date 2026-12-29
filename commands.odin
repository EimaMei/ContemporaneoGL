package ContemporaneoGL


/* TODO: rework this, possibly remove it.
 * Tracks the current state and execution context of rendering commands. */
CommandContext :: struct {
	/* Current framebuffer. */
	fbo_id: u32,

	/* Number of framebuffer attachments pending invalidation. */
	render_pass_invalidate_count: i32,
	/* Attachment enums to invalidate at the end of the current render pass. */
	render_pass_invalidate: [32]u32,
}


RenderPass_Description :: struct #all_or_none {
	target_color: []RenderTarget_Description,
	target_depth: RenderTarget_Description,
	target_stencil: RenderTarget_Description,

	using viewport_desc: Viewport_Description
}

RenderPass_Description_default :: #force_inline proc "contextless" (out: ^RenderPass_Description) {
	out^ = {
		target_color = {},
		target_depth = {},
		target_stencil = {},

		viewport_desc = {},
	}

	RenderTarget_Description_defaultDepth(&out.target_depth)
	RenderTarget_Description_defaultStencil(&out.target_stencil)
	Viewport_Description_default(&out.viewport_desc)
}

RenderTarget_Description :: struct #all_or_none {
	framebuffer: Framebuffer,

	load_operation: LoadOperation,
	store_operation: StoreOperation,

	clear_value: struct #raw_union { color: [4]f32, depth: f32, stencil: u32 },

	mip_level: i32,
	layer: i32,
}

RenderTarget_Description_defaultColor :: #force_inline proc "contextless" (out: ^RenderTarget_Description, color: [4]f32) {
	out^ = {
		framebuffer = {},

		load_operation = .Clear,
		store_operation = .Store,

		clear_value = {color = color},

		mip_level = 0,
		layer = 0,
	}
}

RenderTarget_Description_defaultDepth :: #force_inline proc "contextless" (out: ^RenderTarget_Description) {
	out^ = {
		framebuffer = {},

		load_operation = .Clear,
		store_operation = .DontCare,

		clear_value = {depth = 1.0},

		mip_level = 0,
		layer = 0
	}
}

RenderTarget_Description_defaultStencil :: #force_inline proc "contextless" (out: ^RenderTarget_Description) {
	out^ = {
		framebuffer = {},

		load_operation = .Clear,
		store_operation = .DontCare,

		clear_value = {depth = 0},

		mip_level = 0,
		layer = 0
	}
}

Viewport_Description :: struct #all_or_none {
	viewport: [4]i32,
	min_depth, max_depth: f32
}

Viewport_Description_default :: #force_inline proc "contextless" (out: ^Viewport_Description) {
	out^ = {
		viewport = {},

		min_depth = 0.0,
		max_depth = 1.0
	}
}

DepthStencil_Description :: struct #all_or_none {
	depth_mode: DepthFlags,
	depth_test: DepthOperation,
	depth_bias: f32,
	depth_bias_slope_factor: f32,
	depth_bias_clamp: f32,

	stencil_read_mask: u8,
	stencil_write_mask: u8,
	stencil_front, stencil_back: Stencil
}

DepthStencil_Description_default :: #force_inline proc "contextless" (out: ^DepthStencil_Description) {
	out^ = {
		depth_mode = {},
		depth_test = .Always,
		depth_bias = 0,
		depth_bias_slope_factor = 0,
		depth_bias_clamp = 0,
		stencil_read_mask = 0xFF,
		stencil_write_mask = 0xFF,
		stencil_front = {},
		stencil_back = {},
	}
	stencil_default(&out.stencil_front)
	stencil_default(&out.stencil_back)
}

Blend_Description :: struct #all_or_none {
	color_operation: BlendOperation,
	color_factor_src: BlendFactor,
	color_factor_dst: BlendFactor,

	alpha_operation: BlendOperation,
	alpha_factor_src: BlendFactor,
	alpha_factor_dst: BlendFactor,

	color_write_mask: ColorComponents
}

Blend_Description_default :: #force_inline proc "contextless" (out: ^Blend_Description) {
	out^ = {
		color_operation = .Add,
		color_factor_src = .One,
		color_factor_dst = .Zero,

		alpha_operation = .Add,
		alpha_factor_src = .One,
		alpha_factor_dst = .Zero,

		color_write_mask =  ColorComponents_All
	}
}


Stencil :: struct #all_or_none {
	test: DepthOperation,
	fail_operation: StencilOperation,
	pass_operation: StencilOperation,
	depth_fail_operation: StencilOperation,
	reference: u8
}

stencil_default :: #force_inline proc "contextless" (out: ^Stencil) {
	out^ = {
		test = .Always,
		fail_operation = .Keep,
		pass_operation = .Keep,
		depth_fail_operation = .Keep,
		reference = 0
	}
}


DepthFlags :: bit_set[enum { Read, Write }; u32]

DepthOperation :: enum i32 {
	Never,
	Always,

	Equal,
	NotEqual,

	Less,
	Less_Or_Equal,

	Greater,
	Greater_Or_Equal,
}

LoadOperation :: enum i32 {
	Load,
	Clear,
	DontCare
}

StoreOperation :: enum i32 {
	Store,
	DontCare
}

StencilOperation :: enum i32 {
	Keep,
	Zero,
	Replace,
	Invert,

	Increment,
	IncrementWrap,
	Decrement,
	DecrementWrap
}

BlendOperation :: enum i32 {
	Add,
	Subtract,
	ReverseSubtract,
	Min,
	Max
}

BlendFactor :: enum i32 {
	Zero,
	One,

	SrcColor,
	SrcAlpha,
	OneMinusSrcColor,
	OneMinusSrcAlpha,

	DstColor,
	DstAlpha,
	OneMinusDstColor,
	OneMinusDstAlpha,

	ConstantColor,
	ConstantAlpha,
	OneMinusConsantColor,
	OneMinusConsantAlpha,

	Src1Color,
	OneMinusSrc1Color,
	Src1Alpha,
	OneMinusSrc1Alpha,

	SrcAlphaSaturate,
}

ColorComponents :: bit_set[ColorComponent; u32]

ColorComponent :: enum { Red, Green, Blue, Alpha}

ColorComponents_All :: ColorComponents{.Red, .Green, .Blue, .Alpha}




/* Initializes a command context. */
CommandBuffer_init :: #force_inline proc "contextless" (out: ^CommandContext) {
	out.fbo_id = 0
	out.render_pass_invalidate_count = 0
}

/* TODO */
setViewport :: proc(desc: Viewport_Description) {
	gl.Viewport(**desc.viewport)
	gl.DepthRangef(desc.min_depth, desc.max_depth)
}

/* TODO */
setScissor :: proc(scissor: [4]i32) {
	gl.Enable(gl.SCISSOR_TEST)
	gl.Scissor(**scissor)
}

/* TODO */
setDepthStencilState :: proc(desc: DepthStencil_Description, loc := #caller_location) {
	if desc.depth_mode != {} {
		if .Read in desc.depth_mode {
			gl.Enable(gl.DEPTH_TEST)
		}
		else {
			gl.Disable(gl.DEPTH_TEST)
		}
		gl.DepthFunc(LUT_DEPTH_OPERATION_TO_OPENGL[desc.depth_test])
		gl.DepthMask(.Write in desc.depth_mode)

		if desc.depth_bias != 0 || desc.depth_bias_slope_factor != 0 {
			gl.Enable(gl.POLYGON_OFFSET_FILL)

			if .PolygonOffsetClamp in ctx.features {
				gl.PolygonOffsetClamp(
					desc.depth_bias_slope_factor, desc.depth_bias, desc.depth_bias_clamp
				)
			}
			else {
				if desc.depth_bias_clamp != 0 { error(.MissingFeature, loc) }
				gl.PolygonOffset(desc.depth_bias_slope_factor, desc.depth_bias)
			}
		}
		else {
			gl.Disable(gl.POLYGON_OFFSET_FILL)
		}
	}
	else {
		gl.Disable(gl.DEPTH_TEST)
	}

	is_stencil_enabled :=
		desc.stencil_front.test != .Always ||
		desc.stencil_back.test  != .Always ||

		desc.stencil_front.fail_operation       != .Keep ||
		desc.stencil_front.pass_operation       != .Keep ||
		desc.stencil_front.depth_fail_operation != .Keep ||

		desc.stencil_back.fail_operation       != .Keep ||
		desc.stencil_back.pass_operation       != .Keep ||
		desc.stencil_back.depth_fail_operation != .Keep

	if !is_stencil_enabled {
		gl.Disable(gl.STENCIL_TEST)
		return
	}
	gl.Enable(gl.STENCIL_TEST)

	gl.StencilFuncSeparate(
		gl.FRONT,
		LUT_DEPTH_OPERATION_TO_OPENGL[desc.stencil_front.test],
		cast(i32)desc.stencil_front.reference,
		cast(u32)desc.stencil_read_mask
	)

	gl.StencilFuncSeparate(
		gl.BACK,
		LUT_DEPTH_OPERATION_TO_OPENGL[desc.stencil_back.test],
		cast(i32)desc.stencil_back.reference,
		cast(u32)desc.stencil_read_mask
	)

	gl.StencilMaskSeparate(
		gl.FRONT,
		cast(u32)desc.stencil_write_mask
	)

	gl.StencilMaskSeparate(
		gl.BACK,
		cast(u32)desc.stencil_write_mask
	)

	gl.StencilOpSeparate(
		gl.FRONT,
		LUT_STENCIL_OPERATION_TO_OPENGL[desc.stencil_front.fail_operation],
		LUT_STENCIL_OPERATION_TO_OPENGL[desc.stencil_front.depth_fail_operation],
		LUT_STENCIL_OPERATION_TO_OPENGL[desc.stencil_front.pass_operation]
	)

	gl.StencilOpSeparate(
		gl.BACK,
		LUT_STENCIL_OPERATION_TO_OPENGL[desc.stencil_back.fail_operation],
		LUT_STENCIL_OPERATION_TO_OPENGL[desc.stencil_back.depth_fail_operation],
		LUT_STENCIL_OPERATION_TO_OPENGL[desc.stencil_back.pass_operation]
	)
}

/* TODO */
setBlendState :: proc(desc: Blend_Description) {
	is_blend_enabled :=
		desc.color_operation  != .Add ||
		desc.alpha_operation  != .Add ||
		desc.color_factor_src != .One ||
		desc.color_factor_src != .Zero ||
		desc.alpha_factor_src != .One ||
		desc.alpha_factor_dst != .Zero

	if !is_blend_enabled {
		gl.Disable(gl.BLEND)
		return
	}
	gl.Enable(gl.BLEND)

	gl.BlendEquationSeparate(
		LUT_BLEND_TO_OPENGL[desc.color_operation],
		LUT_BLEND_TO_OPENGL[desc.alpha_operation]
	)

	gl.BlendFuncSeparate(
		LUT_BLEND_FACTOR_TO_OPENGL[desc.color_factor_src],
		LUT_BLEND_FACTOR_TO_OPENGL[desc.color_factor_dst],
		LUT_BLEND_FACTOR_TO_OPENGL[desc.alpha_factor_src],
		LUT_BLEND_FACTOR_TO_OPENGL[desc.alpha_factor_dst]
	)

	gl.ColorMask(
		.Red in desc.color_write_mask,
		.Green in desc.color_write_mask,
		.Blue in desc.color_write_mask,
		.Alpha in desc.color_write_mask
	)
}

/* TODO */
beginRenderPass :: proc(cmd: ^CommandContext, desc: RenderPass_Description, loc := #caller_location) -> bool {
	assert(len(desc.target_color) <= 30)
	_ensure_features({.DirectStateAccess}, loc) or_return
	_validate_swapchain(loc)

	cmd.fbo_id = desc.target_color[0].framebuffer.id

	for target, i in desc.target_color {
		is_window_fbo := (target.framebuffer.id == 0)

		switch target.load_operation {
		case .Load: {}

		case .Clear:
			color := target.clear_value.color
			gl.ClearNamedFramebufferfv(target.framebuffer.id, gl.COLOR, cast(i32)i, &color[0])

		case .DontCare:
			cmd.render_pass_invalidate[cmd.render_pass_invalidate_count] = gl.COLOR if
				is_window_fbo else
				gl.COLOR_ATTACHMENT0 + cast(u32)i
			cmd.render_pass_invalidate_count += 1
		}
	}

	switch desc.target_depth.load_operation {
	case .Load: {}

	case .Clear:
		depth := desc.target_depth.clear_value.depth
		gl.ClearNamedFramebufferfv(desc.target_depth.framebuffer.id, gl.DEPTH, 0, &depth)

	case .DontCare:
		is_window_fbo := (desc.target_depth.framebuffer.id == 0)
		cmd.render_pass_invalidate[cmd.render_pass_invalidate_count] = gl.DEPTH if
			is_window_fbo else
			gl.DEPTH_ATTACHMENT
		cmd.render_pass_invalidate_count += 1
	}

	switch desc.target_stencil.load_operation {
	case .Load: {}

	case .Clear:
		stencil := cast(i32)desc.target_stencil.clear_value.stencil
		gl.ClearNamedFramebufferiv(desc.target_stencil.framebuffer.id, gl.STENCIL, 0, &stencil)

	case .DontCare:
		is_window_fbo := (desc.target_stencil.framebuffer.id == 0)
		cmd.render_pass_invalidate[cmd.render_pass_invalidate_count] = gl.STENCIL if
			is_window_fbo else
			gl.STENCIL_ATTACHMENT
		cmd.render_pass_invalidate_count += 1
	}

	setViewport(desc.viewport_desc)

	return true
}

/* TODO */
endRenderPass :: proc(cmd: ^CommandContext, loc := #caller_location) {
	if cmd.render_pass_invalidate_count > 0 {
		gl.InvalidateNamedFramebufferData(cmd.fbo_id, cmd.render_pass_invalidate_count, &cmd.render_pass_invalidate[0])
		cmd.render_pass_invalidate_count = 0
	}
}

import gl "vendor:OpenGL"