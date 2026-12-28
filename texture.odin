package ContemporaneoGL


TextureDescriptor :: struct #raw_union {
	bindless: u64,
	bindful:  u32,
}

TextureDescription :: struct #all_or_none {
	type: TextureType,
	dimensions: [3]i32,
	mip_count: i32,
	layer_count: i32,
	sample_count: i32,
	format: TextureFormat,
	usage: TextureUsage,
	filter_magnification, filter_minification: TextureFilter,
	mipmap_mode: MipmapMode
}

TextureDescription_default :: #force_inline proc "contextless" (out: ^TextureDescription) {
	out^ = {
		type = .Texture2D,
		dimensions = {},
		mip_count = 1,
		layer_count = 1,
		sample_count = 1,
		format = .None,
		usage = .Sampled,
		filter_magnification = .Linear,
		filter_minification = .Linear,
		mipmap_mode = .Linear
	}
}

TextureType :: enum i32 {
	Texture1D,
	Texture2D,
	Texture3D,

	Cube,
	Cube_Array,

	Texture2D_Array,
}

TextureFormat :: enum i32 {
	None,

	R8_UnsignedNormalized,
	RG8_UnsignedNormalized,
	RGB8_UnsignedNormalized,
	RGBA8_UnsignedNormalized,

	sRGB8_UnsignedNormalized,
	sRGBA8_UnsignedNormalized,

	R8_SignedNormalized,
	RG8_SignedNormalized,
	RGBA8_SignedNormalized,

	R16_Float,
	RG16_Float,
	RGBA16_Float,

	R32_Float,
	RG32_Float,
	RGB32_Float,
	RGBA32_Float,

	RG11_B10_Float,
	RGB10_A2_UnsignedNormalized,

	Depth16_UnsignedNormalized,
	Depth24_UnsignedNormalized_Stencil8_UnsignedInt,
	Depth32_Float,
	Depth32_Float_Stencil8_UnsignedInt,
}

TextureUsage :: enum i32 {
	Sampled,
	Storage,
	ColorAttachment,
	DepthStencilAttachment,
}

TextureFilter :: enum i32 {
	Nearest,
	Linear,
}

MipmapMode :: enum i32 {
	None,
	Nearest,
	Linear,
}

Texture :: struct {
	id: u32,
	handle: u64,
	type: TextureType,
	usage: TextureUsage,
	format: TextureFormat
}

TextureViewDescription :: struct {
	format: TextureFormat,
	base_mip: i32,
	mip_count: i32,
	base_layer: i32,
	layer_count: i32,
}

TextureViewDescription_default :: #force_inline proc "contextless" (out: ^TextureViewDescription) {
	out.format = .None
	out.base_mip = 0
	out.mip_count = -1
	out.base_layer = 0
	out.layer_count = 1//-1
}


createTexture :: proc(desc: TextureDescription, loc := #caller_location) -> (tex: Texture) {
	if desc.format == .None {
		error(.UnspecifiedTextureFormat, loc = loc)
		return
	}

	if .DirectStateAccess not_in ctx.features {
		error(.Unsupported, loc = loc)
		return
	}
	tex.usage = desc.usage
	tex.type = desc.type
	tex.format = desc.format

	native_type := LUT_TEXTURE_TYPE_TO_OPENGL[desc.type]
	gl.CreateTextures(native_type, 1, &tex.id)

	filter_to_GL :: #force_inline proc(filter: TextureFilter, mipmap: MipmapMode) -> (res: i32) {
		switch mipmap {
		case .None:
			switch filter {
			case .Nearest: res = gl.NEAREST
			case .Linear:  res = gl.LINEAR
			}

		case .Nearest:
			switch filter {
			case .Nearest: res = gl.NEAREST_MIPMAP_NEAREST
			case .Linear:  res = gl.LINEAR_MIPMAP_NEAREST
			}

		case .Linear:
			switch filter {
			case .Nearest: res = gl.NEAREST_MIPMAP_LINEAR
			case .Linear:  res = gl.LINEAR_MIPMAP_LINEAR
			}
		}
		return
	}

	gl.TextureParameteri(tex.id, gl.TEXTURE_MAG_FILTER, gl.LINEAR if desc.filter_magnification == .Linear else gl.NEAREST)
	gl.TextureParameteri(tex.id, gl.TEXTURE_MIN_FILTER, filter_to_GL(desc.filter_minification, desc.mipmap_mode))

	switch desc.type {
	case .Texture1D:
		gl.TextureStorage1D(
			tex.id,
			desc.mip_count,
			LUT_TEXTURE_FORMAT_TO_OPENGL[desc.format],
			desc.dimensions.x
		)

	case .Texture2D, .Cube:
		gl.TextureStorage2D(
			tex.id,
			desc.mip_count,
			LUT_TEXTURE_FORMAT_TO_OPENGL[desc.format],
			desc.dimensions.x,
			desc.dimensions.y
		)

	case .Texture3D, .Texture2D_Array, .Cube_Array:
		gl.TextureStorage3D(
			tex.id,
			desc.mip_count,
			LUT_TEXTURE_FORMAT_TO_OPENGL[desc.format],
			desc.dimensions.x,
			desc.dimensions.y,
			desc.dimensions.z,
		)
	}

	if .BindlessTextures in ctx.features {
		tex.handle = gl.GetTextureHandleARB(tex.id)
		assert(tex.handle != 0)
		gl.MakeTextureHandleResidentARB(tex.handle)
	}

	return
}

copyToTexture :: proc(tex: Texture, data: [^]u8, desc: TextureDescription, offset := [3]i32{0, 0, 0}, loc := #caller_location) {
	if tex.id == 0 {
		error(.InvalidTexture, loc = loc)
		return
	}
	if desc.format == .None {
		error(.UnspecifiedTextureFormat, loc = loc)
		return
	}
	if .DirectStateAccess not_in ctx.features {
		error(.Unsupported, loc = loc)
		return
	}

	switch tex.usage {
	case .Storage:
		if .BufferStorage not_in ctx.features {
			error(.Unsupported, loc = loc)
			return
		}
		switch desc.type {
		case .Texture1D:
			panic("Unimplemented")

		case .Texture2D, .Cube:
			gl.TextureSubImage2D(
				tex.id,
				0,
				offset.x, offset.y,
				desc.dimensions.x,
				desc.dimensions.y,
				LUT_TEXTURE_FORMAT_TO_PIXEL_TYPE_OPENGL[desc.format],
				LUT_TEXTURE_FORMAT_TO_DATA_TYPE_OPENGL[desc.format],
				data
			)

		case .Texture3D, .Texture2D_Array, .Cube_Array:
			gl.TextureSubImage3D(
				tex.id,
				0,
				offset.x, offset.y, offset.z,
				desc.dimensions.x,
				desc.dimensions.y,
				desc.dimensions.z,
				LUT_TEXTURE_FORMAT_TO_PIXEL_TYPE_OPENGL[desc.format],
				LUT_TEXTURE_FORMAT_TO_DATA_TYPE_OPENGL[desc.format],
				data
			)

		}


	case .Sampled, .ColorAttachment, .DepthStencilAttachment:
		panic("Unimplemented")
	}

	return
}

texture_createView :: proc(tex: Texture, desc: TextureViewDescription, loc := #caller_location) -> (view: Texture) {
	if tex.id == 0 {
		error(.InvalidTexture, loc = loc)
		return
	}
	if .DirectStateAccess not_in ctx.features {
		error(.Unsupported, loc = loc)
		return
	}
	if .BindlessTextures not_in ctx.features {
		error(.Unsupported, loc = loc)
		return
	}

	mip_count: u32
	if desc.mip_count < 0 {
		count: i32
		gl.GetTextureParameteriv(tex.id, gl.TEXTURE_IMMUTABLE_LEVELS, &count)

		if x := count - desc.base_mip; x >= 0 {
			mip_count = cast(u32)x
		}
		else {
			error(.InvalidCount, loc = loc)
		}
	}
	else {
		mip_count = cast(u32)desc.mip_count
	}

	layer_count: u32
	if desc.layer_count < 0 {
		layers: i32 = 1
		#partial switch tex.type {
		case .Texture2D_Array, .Cube, .Cube_Array:
			gl.GetTextureLevelParameteriv(tex.id, 0, gl.TEXTURE_DEPTH, &layers)
		}

		if x := layers - desc.base_layer; x >= 0 {
			layer_count = cast(u32)x
		}
		else {
			error(.InvalidCount, loc = loc)
		}
	}
	else {
		layer_count = cast(u32)desc.layer_count
	}

	gl.GenTextures(1, &view.id)
	view.usage = tex.usage
	view.format = desc.format if desc.format != .None else tex.format
	view.type = tex.type

	gl.TextureView(
		view.id, LUT_TEXTURE_TYPE_TO_OPENGL[view.type], tex.id,
		LUT_TEXTURE_FORMAT_TO_OPENGL[view.format],
		cast(u32)desc.base_mip,
		mip_count,
		cast(u32)desc.base_layer,
		layer_count
	)

	if .BindlessTextures in ctx.features {
		view.handle = gl.GetTextureHandleARB(view.id)
		gl.MakeTextureHandleResidentARB(view.handle)
	}

	return
}

destroyTextureView :: destroyTexture

destroyTexture :: proc(tex: Texture) {
	id := tex.id
	defer gl.DeleteTextures(1, &id)
	defer if .BindlessTextures in ctx.features {
		gl.MakeTextureHandleNonResidentARB(tex.handle)
	}
}


import gl "vendor:OpenGL"