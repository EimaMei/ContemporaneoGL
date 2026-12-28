package ContemporaneoGL


/* Depth test operation. */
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


DepthFlag :: enum i32 { Read, Write }

DepthFlags :: bit_set[DepthFlag; u32]

/* Depth and stencil state description. */
DepthStencilDescription :: struct #all_or_none {
	depth_mode: DepthFlags,
	depth_test: DepthOperation,
	depth_bias: f32,
	depth_bias_slope_factor: f32,
	depth_bias_clamp: f32,

	stencil_read_mask: u8,
	stencil_write_mask: u8,
	stencil_front, stencil_back: Stencil
}

/* Default values for depth and stencil description. */
depthStencilDescription_default :: #force_inline proc "contextless" (out: ^DepthStencilDescription) {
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

Stencil :: struct #all_or_none {
	test: DepthOperation,
	fail_operation: StencilOperation,
	pass_operation: StencilOperation,
	depth_fail_operation: StencilOperation,
	reference: u8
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

/* Default values for stencil description. */
stencil_default :: #force_inline proc "contextless" (out: ^Stencil) {
	out^ = {
		test = .Always,
		fail_operation = .Keep,
		pass_operation = .Keep,
		depth_fail_operation = .Keep,
		reference = 0
	}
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

ColorComponent :: enum i32 {
	Red,
	Green,
	Blue,
	Alpha
}

ColorComponents :: bit_set[ColorComponent; u32]

ColorComponents_All :: ColorComponents{.Red, .Green, .Blue, .Alpha}

BlendDescription :: struct #all_or_none {
	color_operation: BlendOperation,
	color_factor_src: BlendFactor,
	color_factor_dst: BlendFactor,

	alpha_operation: BlendOperation,
	alpha_factor_src: BlendFactor,
	alpha_factor_dst: BlendFactor,

	color_write_mask: ColorComponents
}

BlendDescription_default :: #force_inline proc "contextless" (out: ^BlendDescription) {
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


import gl "vendor:OpenGL"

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

LUT_BUFFER_TYPE_TO_OPENGL := [BufferType]u32{
	.ShaderStorage       = gl.SHADER_STORAGE_BUFFER,
	.Index               = gl.ELEMENT_ARRAY_BUFFER,
	.DrawIndirectCommand = gl.DRAW_INDIRECT_BUFFER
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