package ContemporaneoGL


/* Tracks the current state and execution context of rendering commands. */
CommandContext :: struct {
	/* Current pipeline, determines the topology for rendering. Cannot be nil. */
	current_pipeline: ^Pipeline,

	/* Current framebuffer. */
	fbo_id: u32,

	/* Number of framebuffer attachments pending invalidation. */
	render_pass_invalidate_count: i32,
	/* Attachment enums to invalidate at the end of the current render pass. */
	render_pass_invalidate: [32]u32,
}

/* Initializes a command context. */
CommandBuffer_init :: #force_inline proc "contextless" (out: ^CommandContext) {
	out.fbo_id = 0
	out.current_pipeline = nil
	out.render_pass_invalidate_count = 0
}

/* Binds a pipeline to the command context. */
setPipeline :: proc(cmd: ^CommandContext, p: ^Pipeline) {
	if ctx.current_program != p.program {
		gl.UseProgram(p.program)
		ctx.current_program = p.program
	}
	cmd.current_pipeline = p
}

RenderPass_Description :: struct #all_or_none {
	framebuffer: Framebuffer,

	target_color: []RenderTarget_Description,
	target_depth: RenderTarget_Description,
	target_stencil: RenderTarget_Description,

	using viewport_desc: Viewport_Description
}

RenderPass_Description_default :: #force_inline proc "contextless" (out: ^RenderPass_Description) {
	out^ = {
		framebuffer = {id = 0},

		target_color = {},
		target_depth = {},
		target_stencil = {},

		viewport_desc = {},
	}

	RenderTarget_Description_defaultDepth(&out.target_depth)
	RenderTarget_Description_defaultStencil(&out.target_stencil)
	Viewport_Description_default(&out.viewport_desc)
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


RenderTarget_Description :: struct #all_or_none {
	load_operation: LoadOperation,
	store_operation: StoreOperation,

	clear_value: union { [4]f32, u32, f32 },

	mip_level: i32,
	layer: i32,
}

RenderTarget_Description_defaultColor :: #force_inline proc "contextless" (out: ^RenderTarget_Description, color: [4]f32) {
	out^ = {
		load_operation = .Load,
		store_operation = .Store,

		clear_value = color,

		mip_level = 0,
		layer = 0,
	}
}

RenderTarget_Description_defaultDepth :: #force_inline proc "contextless" (out: ^RenderTarget_Description) {
	out^ = {
		load_operation = .Clear,

		store_operation = .DontCare,
		clear_value = cast(f32)1.0,

		mip_level = 0,
		layer = 0
	}
}

RenderTarget_Description_defaultStencil :: #force_inline proc "contextless" (out: ^RenderTarget_Description) {
	out^ = {
		load_operation = .Clear,

		store_operation = .DontCare,
		clear_value = cast(u32)0,

		mip_level = 0,
		layer = 0
	}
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

/* Begins the render pass. */
beginRenderPass :: proc(cmd: ^CommandContext, desc: RenderPass_Description, loc := #caller_location) {
	assert(len(desc.target_color) <= 30)
	if .DirectStateAccess not_in ctx.features {
		error(.Unsupported, loc)
		return
	}

	cmd.fbo_id = desc.framebuffer.id
	is_window_fbo := (cmd.fbo_id == 0)

	for target, i in desc.target_color {
		switch target.load_operation {
		case .Load: {}

		case .Clear:
			color := target.clear_value.([4]f32)
			gl.ClearNamedFramebufferfv(
				desc.framebuffer.id, gl.COLOR, cast(i32)i, &color[0]
			)

		case .DontCare:
			cmd.render_pass_invalidate[cmd.render_pass_invalidate_count] = gl.COLOR if is_window_fbo else gl.COLOR_ATTACHMENT0 + cast(u32)i
			cmd.render_pass_invalidate_count += 1
		}
	}

	switch desc.target_depth.load_operation {
	case .Load: {}

	case .Clear:
		depth := desc.target_depth.clear_value.(f32)
		gl.ClearNamedFramebufferfv(
			desc.framebuffer.id, gl.DEPTH, 0, &depth,
		)

	case .DontCare:
		cmd.render_pass_invalidate[cmd.render_pass_invalidate_count] = gl.DEPTH if is_window_fbo else gl.DEPTH_ATTACHMENT
		cmd.render_pass_invalidate_count += 1
	}

	switch desc.target_stencil.load_operation {
	case .Load: {}

	case .Clear:
		stencil := cast(i32)desc.target_stencil.clear_value.(u32)
		gl.ClearNamedFramebufferiv(
			desc.framebuffer.id,
			gl.STENCIL,
			0,
			&stencil,
		)

	case .DontCare:
		cmd.render_pass_invalidate[cmd.render_pass_invalidate_count] = gl.STENCIL if is_window_fbo else gl.STENCIL_ATTACHMENT
		cmd.render_pass_invalidate_count += 1
	}

	setViewport(desc.viewport_desc)
}

endRenderPass :: proc(cmd: ^CommandContext, loc := #caller_location) {
	if cmd.render_pass_invalidate_count > 0 {
		gl.InvalidateNamedFramebufferData(cmd.fbo_id, cmd.render_pass_invalidate_count, &cmd.render_pass_invalidate[0])
		cmd.render_pass_invalidate_count = 0
	}
}

setViewport :: proc(desc: Viewport_Description) {
	gl.Viewport(**desc.viewport)
	gl.DepthRangef(desc.min_depth, desc.max_depth)
}

setDepthStencilState :: proc(desc: DepthStencilDescription, loc := #caller_location) {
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

setBlendState :: proc(desc: BlendDescription) {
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

setScissor :: proc(scissor: [4]i32) {
	gl.Enable(gl.SCISSOR_TEST)
	gl.Scissor(**scissor)
}

import gl "vendor:OpenGL"