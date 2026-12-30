package ContemporaneoGL


/* Type of OpenGL buffer memory that have to be manually in accordance to the VAO. */
_BindType :: enum {
	/* Index buffer (IBO). */
	Index,
	/* Draw Indirect Command (DIC). Enables multi-draw as well as indirect rendering. */
	DrawIndirectCommand,
}

/* Binds an IBO or a DIC to the current context. */
_bindBuffer :: proc(mem: Memory, binding: _BindType, loc := #caller_location) {
	ctx := ctx.current_swapchain
	if ctx.current_buffer[binding] == mem.id || mem.id == 0 {
		return
	}
	ctx.current_buffer[binding] = mem.id

	if binding == .Index {
		gl.VertexArrayElementBuffer(ctx.dummy_vao, mem.id)
	}
	else {
		gl.BindBuffer(gl.DRAW_INDIRECT_BUFFER, mem.id)
	}

	return
}


_allocate_object :: proc($T: typeid, alloc: runtime.Allocator, loc: runtime.Source_Code_Location) -> (res: ^T) {
	t, err := new(T, alloc)
	switch err {
		case .None: {}
		case .Out_Of_Memory: error(.OutOfMemory, loc); return
		case .Invalid_Pointer, .Invalid_Argument: error(.InvalidArgument, loc); return
		case .Mode_Not_Implemented: error(.Unsupported, loc); return
	}

	res = t
	return
}

_ensure_features :: #force_inline proc($features: OpenGL_Features, loc: runtime.Source_Code_Location) -> (is_ok: bool) {
	for feature in features {
		if !context_hasFeature(feature) {
			error(.Unsupported, loc, feature)
			return
		}
	}

	is_ok = true
	return
}

_validate_swapchain :: proc(loc: runtime.Source_Code_Location, check_pipeline := false) {
	if !context_isEnabled(.Debug_PedanticValidation) { return }
	value: i32

	s := ctx.current_swapchain
	ensure(
		s != nil,
		"A swapchain has not been set. Please call 'swapchainSet' or, if you haven't already, create a swapchain _right after_ " +
		"creating the context.", loc
	)

	ensure(s.window != nil, "A swapchain must have a preassigned window.", loc)

	current_ctx := ctx.opengl_context_proc(.GetCurrentContext).ctx
	if current_ctx != nil {
		ctx := ctx.opengl_context_proc(.window_getContext, {window = s.window}).ctx

		ensure(
			ctx == nil || current_ctx == ctx,
			"For whatever bizarre reason, the currently bound OpenGL context is not the same as the currently bound swapchain's. " +
			"Might be a library bug.", loc
		)
	}
	
	gl.GetIntegerv(gl.VERTEX_ARRAY_BINDING, &value)
	ensure(
		s.dummy_vao == cast(u32)value,
		"For whatever bizarre reason, the VAO bound to the current OpenGL context is not the same as the CGL swapchain's. " +
		"Might be a library bug.", loc
	)

	gl.GetIntegerv(gl.ELEMENT_ARRAY_BUFFER_BINDING, &value)
	ensure(
		s.current_buffer[.Index] == cast(u32)value,
		"For whatever bizarre reason, the IBO bound to the current OpenGL context is not the same as the CGL swapchain's. " +
		"Might be a library bug.", loc
	)

	gl.GetIntegerv(gl.DRAW_INDIRECT_BUFFER_BINDING, &value)
	ensure(
		s.current_buffer[.DrawIndirectCommand] == cast(u32)value,
		"For whatever bizarre reason, the DIC bound to the current OpenGL context is not the same as the CGL swapchain's. " +
		"Might be a library bug.", loc
	)

	if check_pipeline {
		ensure(s.current_pipeline != nil, "A pipeline has not been set. Please call 'setPipeline'.", loc)
		_validate_pipeline(loc, s.current_pipeline)
	}
}

_validate_buffer :: proc(loc: runtime.Source_Code_Location, mem: Memory, count, type_size, stride: int) {
	if !context_isEnabled(.Debug_PedanticValidation) { return }
	value: i64

	stride := stride
	if stride == 0 { stride = type_size }

	ensure(
		gl.IsBuffer(mem.id),
		"Provided memory is not a valid buffer. Either the buffer is genuinely invalid or, if multiple windows are used," +
		" shared OpenGL context functionality is not being utilized.", loc
	)
	ensure(mem.offset % stride == 0, "Invalid alignment. Most likely the offset is bad.", loc = loc)

	gl.GetNamedBufferParameteri64v(mem.id, gl.BUFFER_SIZE, &value)
	ensure(
		value == cast(i64)mem.size,
		"For whatever bizarre reason, the memory's size from the OpenGL context differs from CGL's. " +
		"Might be a library bug.", loc
	)

	ensure(count > 0, "Index count is zero or negative.", loc)
	ensure(type_size * count <= mem.size, "Index count times the type size is larger than the size of the IBO.", loc)


}

_validate_pipeline :: proc(loc: runtime.Source_Code_Location, p: ^Pipeline) {
	if !context_isEnabled(.Debug_PedanticValidation) { return }
	value: i32

	ensure(p != nil, "Pipeline cannot be nil.", loc)

	gl.GetIntegerv(gl.CURRENT_PROGRAM, &value)
	ensure(
		p.program == cast(u32)value,
		"For whatever bizarre reason, the program bound to the current OpenGL context is not the same as the CGL swapchain's. " +
		"Might be a library bug.", loc
	)

	ensure(
		gl.IsProgram(p.program),
		"Provided pipeline has invalid OpenGL program. Might be a library bug?", loc
	)
}

_validate_draw :: proc(index_type: IndexType, ibo: Memory, index_count: int, loc: runtime.Source_Code_Location) {
	if !context_isEnabled(.Debug_PedanticValidation) { return }
	value: i32

	s := ctx.current_swapchain
	_validate_swapchain(loc, true)

	type_size: int
	switch index_type {
	case .Unsigned_8bit:  type_size = 1
	case .Unsigned_16bit: type_size = 2
	case .Unsigned_32bit: type_size = 4
	}

	_validate_buffer(loc, ibo, index_count, type_size, 0)

	values: [2]i32
	props := [?]u32{gl.BUFFER_BINDING, gl.REFERENCED_BY_VERTEX_SHADER}

	for name, i in s.current_pipeline.resource_bindings {
		gl.GetProgramResourceiv(s.current_pipeline.program, gl.SHADER_STORAGE_BLOCK, cast(u32)i, 2, &props[0], 2, nil, &values[0])

		if values[0] == 0 {
			bound_buffer: i32 = 0
			gl.GetIntegeri_v(gl.SHADER_STORAGE_BUFFER_BINDING, 0, &bound_buffer)

			ensure(
				bound_buffer != 0,
				"Resource binding 0 exists in the vertex shader, yet has not been set. Very suspicious, did you forget to call 'bindMemory' " +
				"before the draw call?", loc
			)
			break
		}
	}
}

_validate_shared_context :: proc(loc: runtime.Source_Code_Location, new_swapchain: ^Swapchain) {
	if !context_isEnabled(.Debug_PedanticValidation) { return }

	old_swapchain := ctx.current_swapchain
	swapchainSet(new_swapchain)

	dummy: u32
	gl.CreateBuffers(1, &dummy)
	defer gl.DeleteBuffers(1, &dummy)

	ensure(gl.IsBuffer(dummy), "???", loc = loc)
	
	swapchainSet(old_swapchain)

	ensure(
		gl.IsBuffer(dummy),
		"Another swapchain has been created, however one of them is bound to a window that doesn't have a shared OpenGL " +
		"context. Please make sure to create the 2nd window that shares an OpenGL context with the first one.", loc = loc
	)
}

LUT_DEPTH_OPERATION_TO_OPENGL := [DepthOperation]u32{
	.Never            = gl.NEVER,
	.Always           = gl.ALWAYS,
	.Equal            = gl.EQUAL,
	.NotEqual         = gl.NOTEQUAL,
	.Less             = gl.LESS,
	.Less_Or_Equal    = gl.LEQUAL,
	.Greater          = gl.GREATER,
	.Greater_Or_Equal = gl.GEQUAL
}

LUT_STENCIL_OPERATION_TO_OPENGL := [StencilOperation]u32{
	.Keep          = gl.KEEP,
	.Zero          = gl.ZERO,
	.Replace       = gl.REPLACE,
	.Invert        = gl.INVERT,
	.Increment 	   = gl.INCR,
	.IncrementWrap = gl.INCR_WRAP,
	.Decrement     = gl.DECR,
	.DecrementWrap = gl.DECR_WRAP
}

LUT_BLEND_TO_OPENGL := [BlendOperation]u32{
	.Add             = gl.FUNC_ADD,
	.Subtract        = gl.FUNC_SUBTRACT,
	.ReverseSubtract = gl.FUNC_REVERSE_SUBTRACT,
	.Min             = gl.MIN,
	.Max             = gl.MAX
}

LUT_BLEND_FACTOR_TO_OPENGL := [BlendFactor]u32{
	.Zero                 = gl.ZERO,
	.One                  = gl.ONE,

	.SrcColor             = gl.SRC_COLOR,
	.SrcAlpha             = gl.SRC_ALPHA,
	.OneMinusSrcColor     = gl.ONE_MINUS_SRC_COLOR,
	.OneMinusSrcAlpha     = gl.ONE_MINUS_SRC_ALPHA,

	.DstColor             = gl.DST_COLOR,
	.DstAlpha             = gl.DST_ALPHA,
	.OneMinusDstColor     = gl.ONE_MINUS_DST_COLOR,
	.OneMinusDstAlpha     = gl.ONE_MINUS_DST_ALPHA,

	.ConstantColor        = gl.CONSTANT_COLOR,
	.ConstantAlpha        = gl.CONSTANT_ALPHA,
	.OneMinusConsantColor = gl.ONE_MINUS_CONSTANT_COLOR,
	.OneMinusConsantAlpha = gl.ONE_MINUS_CONSTANT_ALPHA,

	.Src1Color            = gl.SRC1_COLOR,
	.OneMinusSrc1Color    = gl.ONE_MINUS_SRC1_COLOR,
	.Src1Alpha            = gl.SRC1_ALPHA,
	.OneMinusSrc1Alpha    = gl.ONE_MINUS_SRC1_ALPHA,

	.SrcAlphaSaturate     = gl.SRC_ALPHA_SATURATE
}

LUT_TEXTURE_TYPE_TO_OPENGL := [TextureType]u32{
	.Texture1D = gl.TEXTURE_1D,
	.Texture2D = gl.TEXTURE_2D,
	.Texture3D = gl.TEXTURE_3D,

	.Cube = gl.TEXTURE_CUBE_MAP,
	.Cube_Array = gl.TEXTURE_CUBE_MAP_ARRAY,

	.Texture2D_Array = gl.TEXTURE_2D_ARRAY,
}

LUT_TEXTURE_FORMAT_TO_OPENGL := [TextureFormat]u32{
	.None = 0,

	.R8_UnsignedNormalized = gl.R8,
	.RG8_UnsignedNormalized = gl.RG8,
	.RGB8_UnsignedNormalized = gl.RGB8,
	.RGBA8_UnsignedNormalized = gl.RGBA8,

	.sRGB8_UnsignedNormalized = gl.SRGB8,
	.sRGBA8_UnsignedNormalized = gl.SRGB8_ALPHA8,


	.R8_SignedNormalized = gl.R8_SNORM,
	.RG8_SignedNormalized = gl.RG8_SNORM,
	.RGBA8_SignedNormalized = gl.RGBA8_SNORM,

	.R16_Float = gl.R16F,
	.RG16_Float = gl.RG16F,
	.RGBA16_Float = gl.RGBA16F,

	.R32_Float = gl.R32F,
	.RG32_Float = gl.RG32F,
	.RGB32_Float = gl.RGB32F,
	.RGBA32_Float = gl.RGBA32F,

	.RG11_B10_Float = gl.R11F_G11F_B10F,
	.RGB10_A2_UnsignedNormalized = gl.RGB10_A2,

	.Depth16_UnsignedNormalized = gl.DEPTH_COMPONENT16,
	.Depth24_UnsignedNormalized_Stencil8_UnsignedInt = gl.DEPTH24_STENCIL8,
	.Depth32_Float = gl.DEPTH_COMPONENT32F,
	.Depth32_Float_Stencil8_UnsignedInt = gl.DEPTH32F_STENCIL8,
}

LUT_TEXTURE_FORMAT_TO_PIXEL_TYPE_OPENGL := [TextureFormat]u32{
	.None = 0,

	.R8_UnsignedNormalized    = gl.RED,
	.RG8_UnsignedNormalized   = gl.RG,
	.RGB8_UnsignedNormalized  = gl.RGB,
	.RGBA8_UnsignedNormalized = gl.RGBA,

	.sRGB8_UnsignedNormalized  = gl.RGB,
	.sRGBA8_UnsignedNormalized = gl.RGBA,

	.R8_SignedNormalized    = gl.RED,
	.RG8_SignedNormalized   = gl.RG,
	.RGBA8_SignedNormalized = gl.RGBA,

	.R16_Float    = gl.RED,
	.RG16_Float   = gl.RG,
	.RGBA16_Float = gl.RGBA,

	.R32_Float    = gl.RED,
	.RG32_Float   = gl.RG,
	.RGB32_Float  = gl.RGB,
	.RGBA32_Float = gl.RGBA,

	.RG11_B10_Float              = gl.RGB,
	.RGB10_A2_UnsignedNormalized = gl.RGBA,

	.Depth16_UnsignedNormalized               = gl.DEPTH_COMPONENT,
	.Depth24_UnsignedNormalized_Stencil8_UnsignedInt = gl.DEPTH_STENCIL,
	.Depth32_Float                            = gl.DEPTH_COMPONENT,
	.Depth32_Float_Stencil8_UnsignedInt              = gl.DEPTH_STENCIL,
}

// TODO(EimaMei): This is really funky.
LUT_TEXTURE_FORMAT_TO_DATA_TYPE_OPENGL := [TextureFormat]u32{
	.None = 0,

	.R8_UnsignedNormalized    = gl.UNSIGNED_BYTE,
	.RG8_UnsignedNormalized   = gl.UNSIGNED_BYTE,
	.RGB8_UnsignedNormalized  = gl.UNSIGNED_BYTE,
	.RGBA8_UnsignedNormalized = gl.UNSIGNED_BYTE,

	.sRGB8_UnsignedNormalized  = gl.UNSIGNED_BYTE,
	.sRGBA8_UnsignedNormalized = gl.UNSIGNED_BYTE,

	.R8_SignedNormalized    = gl.BYTE,
	.RG8_SignedNormalized   = gl.BYTE,
	.RGBA8_SignedNormalized = gl.BYTE,

	.R16_Float    = gl.HALF_FLOAT,
	.RG16_Float   = gl.HALF_FLOAT,
	.RGBA16_Float = gl.HALF_FLOAT,

	.R32_Float    = gl.FLOAT,
	.RG32_Float   = gl.FLOAT,
	.RGB32_Float  = gl.FLOAT,
	.RGBA32_Float = gl.FLOAT,

	.RG11_B10_Float              = gl.UNSIGNED_INT_10F_11F_11F_REV,
	.RGB10_A2_UnsignedNormalized = gl.UNSIGNED_INT_2_10_10_10_REV,

	.Depth16_UnsignedNormalized               = gl.UNSIGNED_SHORT,
	.Depth24_UnsignedNormalized_Stencil8_UnsignedInt = gl.UNSIGNED_INT_24_8,
	.Depth32_Float                            = gl.FLOAT,
	.Depth32_Float_Stencil8_UnsignedInt       = gl.FLOAT_32_UNSIGNED_INT_24_8_REV,
}

LUT_TOPOLOGY_TO_OPENGL := [Topology]u32{
	.Triangle_List  = gl.TRIANGLES,
	.Triangle_Fan   = gl.TRIANGLE_FAN,
	.Triangle_Strip = gl.TRIANGLE_STRIP
}

LUT_INDICES_TO_OPENGL := [IndexType]u32{
	.Unsigned_8bit  = gl.UNSIGNED_BYTE,
	.Unsigned_16bit = gl.UNSIGNED_SHORT,
	.Unsigned_32bit = gl.UNSIGNED_INT,
}


import "base:runtime"
import gl "vendor:OpenGL"