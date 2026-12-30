package ContemporaneoGL


/* OpenGL representation of a pipeline (pipelines don't exist per se in OpenGL). */
Pipeline :: struct {
	/* Allocator used to allocate the structure. */
	alloc: runtime.Allocator,
	/* Program ID. */
	program: u32,
	/* Topology used for draw commands which use this pipeline. */
	topology: Topology,

	/* TODO */
	resource_bindings: map[string]i32,
}

/* Interpretation scheme that determines how a stream of vertices is represented when being rendered. */
Topology :: enum i32 {
	/* Equivalent to 'GL_TRIANGLES'. */
	Triangle_List,
	/* Equivalent to 'GL_TRIANGLE_STRIP'. */
	Triangle_Strip,
	/* Equivalent to 'GL_TRIANGLE_FAN'. */
	Triangle_Fan,
}

/*
 * Describes how the rastizer should function.
 *
 * IMPORTANT NOTE: Because of how OpenGL (with it being 2 APIs), CGL cannot set the sample count nor the depth & stencil
 * formats of the window framebuffer. To counteract this, the library checks if the window framebuffer corresponds to the
 * rasterizer's description. If it doesn't, either 'PipelineCreation_WrongSampleCount' or
 * 'PipelineCreation_WrongDepthStencilFormat' is emitted, meaning you have to check if your library of choice creates
 * the OpenGL context you want. */
Rasterizer_Description :: struct #all_or_none {
	/* See type's documentation. */
	topology: Topology,
	/* See type's documentation. */
	cull: Cull,
	/* Enables alpha-to-coverage, converting fragment alpha into a multisample coverage mask. */
	alpha_to_coverage: bool,
	/* Number of samples used for multisample rendering. */
	sample_count: i32,
	/* Format of the depth-stencil attachment used by the pipeline. */
	depth_stencil_format: TextureFormat,
}

Rasterizer_Description_default :: #force_inline proc (out: ^Rasterizer_Description,
                                                      topology := Topology.Triangle_List,
                                                      cull := Cull.None,
                                                      alpha_to_coverage := false,
                                                      sample_count: i32 = 1,
                                                      depth_stencil_format := TextureFormat.None
													) {
	out^ = {
		topology = topology,
		cull = cull,
		alpha_to_coverage = alpha_to_coverage,
		sample_count = sample_count,
		depth_stencil_format = depth_stencil_format
	}
}

/* Rasterization operation that determines if a triangle should be discarded based on its facing direction */
Cull :: enum i32 {
	/* No culling. */
	None,
	/* Counter-clockwise winding defines front-facing polygons. Back-facing polygons are culled. */
	CounterClockwise,
	/* Clockwise winding defines front-facing polygons. Back-facing polygons are culled. */
	Clockwise,
	/* Cull all polygons, regardless of their winding. */
	All
}

createPipeline :: proc(vertex_shader_glsl, pixel_shader_glsl: string,
                       desc: Rasterizer_Description,
                       alloc := context.allocator,
                       loc := #caller_location) -> (p: ^Pipeline) {
	_validate_swapchain(loc)
	p = _allocate_object(Pipeline, alloc, loc)
	if p == nil { return }
	p.alloc = alloc

	shaders := []string{vertex_shader_glsl, pixel_shader_glsl}

	for &shader in shaders {
		copy := shader
		line, is_ok := strings.split_lines_iterator(&copy)

		if strings.index(line, "#version") != -1 {
			continue
		}

		b := strings.builder_make_len_cap(0, 16 + len(shader), context.temp_allocator, loc) or_continue
		strings.write_string(&b, "#version ")
		strings.write_byte(&b, '0' + cast(byte)ctx.info.version[0])
		strings.write_byte(&b, '0' + cast(byte)ctx.info.version[1])
		strings.write_string(&b, "0\n\n")
		strings.write_string(&b, shader)

		shader = strings.to_string(b)
	}

	is_ok: bool
	p.program, is_ok = gl.load_shaders_source(shaders[0], shaders[1])
	if !is_ok {
		error(.PipelineCreation_FailedProgram, loc = loc)
		return
	}


	num_resources: i32
	gl.GetProgramInterfaceiv(p.program, gl.SHADER_STORAGE_BLOCK, gl.ACTIVE_RESOURCES, &num_resources)

	if num_resources > 0 {
		p.resource_bindings = make(map[string]i32, p.alloc)
		reserve(&p.resource_bindings, num_resources)

		if p.resource_bindings == nil { destroyPipeline(p); return nil }

		for i in 0..<cast(u32)num_resources {
			property: u32 = gl.NAME_LENGTH

			length: i32
			gl.GetProgramResourceiv(p.program, gl.SHADER_STORAGE_BLOCK, i, 1, &property, 1, nil, &length)

			ptr, _ := runtime.mem_alloc_non_zeroed(cast(int)length - 1, allocator = p.alloc, loc = loc)
			gl.GetProgramResourceName(p.program, gl.SHADER_STORAGE_BLOCK, i, length, nil, raw_data(ptr))

			binding: i32
			property = gl.BUFFER_BINDING
			gl.GetProgramResourceiv(p.program, gl.SHADER_STORAGE_BLOCK, i, 1, &property, 1, nil, &binding)

			p.resource_bindings[cast(string)ptr[:length - 1]] = binding
		}
	}

	p.topology = desc.topology

	switch desc.cull {
	case .None:
		gl.Disable(gl.CULL_FACE)

	case .CounterClockwise:
		gl.Enable(gl.CULL_FACE)
		gl.FrontFace(gl.CCW)
		gl.CullFace(gl.BACK)

	case .Clockwise:
		gl.Enable(gl.CULL_FACE)
		gl.FrontFace(gl.CW)
		gl.CullFace(gl.BACK)

	case .All:
		gl.Enable(gl.CULL_FACE)
		gl.CullFace(gl.FRONT_AND_BACK)
	}

	if desc.alpha_to_coverage { gl.Enable(gl.SAMPLE_ALPHA_TO_COVERAGE) }
	else                      { gl.Disable(gl.SAMPLE_ALPHA_TO_COVERAGE) }

	samples: i32
	gl.GetIntegerv(gl.SAMPLES, &samples)

	switch {
	case desc.sample_count == 1 && (samples == 0 || samples == 1): {}
	case desc.sample_count > 1 && desc.sample_count == samples: {}
	case desc.sample_count <= 0: error(.InvalidArgument, loc = loc)
	case: error(.PipelineCreation_WrongSampleCount, loc = loc)
	}

	if desc.depth_stencil_format != .None {
		depth_bit_size, stencil_bit_size, depth_format, stencil_format: i32
		gl.GetFramebufferAttachmentParameteriv(
			gl.DRAW_FRAMEBUFFER,
			gl.DEPTH,
			gl.FRAMEBUFFER_ATTACHMENT_DEPTH_SIZE,
			&depth_bit_size
		)
		gl.GetFramebufferAttachmentParameteriv(
			gl.DRAW_FRAMEBUFFER,
			gl.STENCIL,
			gl.FRAMEBUFFER_ATTACHMENT_STENCIL_SIZE,
			&stencil_bit_size
		)
		gl.GetFramebufferAttachmentParameteriv(
			gl.DRAW_FRAMEBUFFER,
			gl.DEPTH,
			gl.FRAMEBUFFER_ATTACHMENT_COMPONENT_TYPE,
			&depth_format
		)
		gl.GetFramebufferAttachmentParameteriv(
			gl.DRAW_FRAMEBUFFER,
			gl.STENCIL,
			gl.FRAMEBUFFER_ATTACHMENT_COMPONENT_TYPE,
			&stencil_format
		)

		switch {
		case desc.depth_stencil_format == .Depth16_UnsignedNormalized &&
			depth_bit_size >= 16 &&
			depth_format == gl.UNSIGNED_NORMALIZED: {}

		case desc.depth_stencil_format == .Depth24_UnsignedNormalized_Stencil8_UnsignedInt &&
			depth_bit_size >= 24 &&
			depth_format == gl.UNSIGNED_NORMALIZED &&
			stencil_bit_size >= 8 &&
			(stencil_format == gl.UNSIGNED_NORMALIZED || stencil_format == gl.UNSIGNED_INT): {}

		case desc.depth_stencil_format == .Depth32_Float &&
			depth_bit_size >= 32 &&
			depth_format == gl.FLOAT: {}

		case desc.depth_stencil_format == .Depth32_Float_Stencil8_UnsignedInt &&
			depth_bit_size >= 32 &&
			depth_format == gl.UNSIGNED_NORMALIZED &&
			stencil_bit_size >= 8 &&
			stencil_format == gl.UNSIGNED_NORMALIZED: {}

		case: error(.PipelineCreation_WrongDepthStencilFormat, loc)
		}
	}

	return
}

destroyPipeline :: proc(p: ^Pipeline, loc := #caller_location) {
	assert(p != nil, loc = loc)
	defer runtime.free(p, p.alloc)
	defer gl.DeleteProgram(p.program)
	defer if p.resource_bindings != nil {
		defer delete(p.resource_bindings)
		defer for name in p.resource_bindings {
			runtime.free(raw_data(name), p.alloc, loc)
		}
	}
}

/* Binds a pipeline to the current swapchain. */
setPipeline :: proc(p: ^Pipeline, loc := #caller_location) {
	_validate_swapchain(loc)

	if ctx.current_swapchain.current_pipeline != p {
		ctx.current_swapchain.current_pipeline = p
		gl.UseProgram(p.program)
	}
}

/* Returns the index to a resource binding depending on the layout name. If not found, returns -1.  */
pipeline_findResourceBinding :: proc(p: ^Pipeline, name: string, loc := #caller_location) -> i32 {
	assert(p != nil, loc = loc)
	if p.resource_bindings == nil { return -1 }

	binding, is_ok := p.resource_bindings[name]
	return binding if is_ok else -1
}

import "base:runtime"
import gl "vendor:OpenGL"
import "core:strings"