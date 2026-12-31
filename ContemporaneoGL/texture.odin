package ContemporaneoGL


Texture_Description :: struct #all_or_none {
	/* See type's documentation. */
	type: Texture_Type,
	/* Dimensions of the texture. Refer to the documentation of 'Texture_Type' to see what each value corresponds to. */
	dimensions: [3]i32,

	/* Number of mip maps. */
	mip_count: i32,
	/* CURRENTLY UNSUPPORTED | TODO */
	sample_count: i32,

	/* See type's documentation. */
	format: Texture_Format,
	/* See type's documentation. */
	usage: Texture_Usage,

	/* See type's documentation. */
	filter_magnification, filter_minification: Texture_Filter,
	/* See type's documentation. */
	mipmap_mode: MipmapMode
}

Texture_Description_default :: #force_inline proc (out: ^Texture_Description,

                                                   type := Texture_Type.Texture2D,
                                                   dimensions := [3]i32{},
                                                   format := Texture_Format.None,
                                                   usage := Texture_Usage.Sampled,

                                                   filter_magnification := Texture_Filter.Linear,
                                                   filter_minification := Texture_Filter.Linear,

                                                   mipmap_mode := Texture_Filter.Linear,
                                                   ) {
	out^ = {
		type = type,
		dimensions = dimensions,

		mip_count = 1,
		sample_count = 1,

		format = format,
		usage = usage,

		filter_magnification = .Linear,
		filter_minification = .Linear,
		mipmap_mode = .Linear
	}
}

TextureViewDescription :: struct {
	format: Texture_Format,
	base_mip: i32,
	mip_count: i32,
	base_layer: i32,
	layer_count: i32,
}

TextureViewDescription_default :: #force_inline proc (out: ^TextureViewDescription) {
	out.format = .None
	out.base_mip = 0
	out.mip_count = -1
	out.base_layer = 0
	out.layer_count = 1//-1
}

Texture :: struct {
	id: u32,
	handle: u64,
	type: Texture_Type,
	usage: Texture_Usage,
	format: Texture_Format
}

TextureDescriptor :: struct #raw_union {
	bindless: u64,
	bindful:  u32,
}


/* Defines the layout of the texture data. */
Texture_Type :: enum i32 {
	/* One-dimensional (length: .x). */
	Texture1D,
	/* Two-dimensional (width: .x; height: .y). */
	Texture2D,
	/* Three-dimensional (width: .x; height: .y; length/depth: .z). */
	Texture3D,

	/* Cubemaps. A set of six 2D face images (same as Texture2D). */
	Cube,
	/* Array of cubemaps. (width: .x; height: .y; count: .z). */
	Cube_Array,

	/* Array of 2D textures. (same as Cube_Array). */
	Texture2D_Array,
}

/* Defines the unit of a pixel for the texture. */
Texture_Format :: enum i32 {
	/* TODO */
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

/* TODO */
Texture_Usage :: enum i32 {
	Sampled,
	Storage,
	ColorAttachment,
	DepthStencilAttachment,
}

/* TODO */
Texture_Filter :: enum i32 {
	Nearest,
	Linear,
}

/* TODO */
MipmapMode :: enum i32 {
	None,
	Nearest,
	Linear,
}



createTexture :: proc(desc: Texture_Description, loc := #caller_location) -> (tex: Texture) {
	if !_ensure_features({.TexStorage, .DirectStateAccess}, loc) { return }
	if desc.format == .None {
		error(.UnspecifiedTexture_Format, loc = loc)
		return
	}
	assert(desc.sample_count == 1, "TODO: desc.sample_count must be 1 for now, as it's currently unsupported.", loc)

	tex.usage = desc.usage
	tex.type = desc.type
	tex.format = desc.format

	native_type := LUT_TEXTURE_TYPE_TO_OPENGL[desc.type]
	gl.CreateTextures(native_type, 1, &tex.id)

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

	filter_to_GL :: #force_inline proc(filter: Texture_Filter, mipmap: MipmapMode) -> (res: i32) {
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

	return
}

copyToTexture :: proc(tex: Texture, data: [^]u8, size := [3]i32{0, 0, 0}, offset := [3]i32{0, 0, 0}, loc := #caller_location) {
	if !_ensure_features({.TexStorage, .DirectStateAccess}, loc) { return }
	if tex.id == 0 {
		error(.InvalidTexture, loc = loc)
		return
	}

	switch tex.usage {
	case .Sampled:
		if .BufferStorage not_in ctx.features {
			error(.Unsupported, loc = loc)
			return
		}
		switch tex.type {
		case .Texture1D:
			assert(size.x > 0, "Length of 1D texture should be larger than zero.", loc)
			panic("Unimplemented")

		case .Texture2D, .Cube:
			assert(size.x > 0, "Width of 2D texture/Cube should be larger than zero.", loc)
			assert(size.y > 0, "Height of 2D texture/Cube should be larger than zero.", loc)
			gl.TextureSubImage2D(
				tex.id, 0,
				offset.x, offset.y, size.x, size.y,
				LUT_TEXTURE_FORMAT_TO_PIXEL_TYPE_OPENGL[tex.format], LUT_TEXTURE_FORMAT_TO_DATA_TYPE_OPENGL[tex.format],
				data
			)

		case .Texture3D, .Texture2D_Array, .Cube_Array:
			assert(size.x > 0, "Width of Texture3D/Texture2D_Array/Cube_Array should be larger than zero.", loc)
			assert(size.y > 0, "Height of Texture3D/Texture2D_Array/Cube_Array should be larger than zero.", loc)
			assert(tex.type == .Texture3D && size.z >= 0, "Index of Texture2D_Array/Cube_Array should not be negative.", loc)
			assert(tex.type != .Texture3D && size.z > 0, "Length of Texture3D should not be negative.", loc)

			gl.TextureSubImage3D(
				tex.id, 0,
				offset.x, offset.y, offset.z, size.x, size.y, size.z,
				LUT_TEXTURE_FORMAT_TO_PIXEL_TYPE_OPENGL[tex.format], LUT_TEXTURE_FORMAT_TO_DATA_TYPE_OPENGL[tex.format],
				data
			)

		}


	case .Storage, .ColorAttachment, .DepthStencilAttachment:
		panic("Unimplemented")
	}

	return
}

texture_createView :: proc(tex: Texture, desc: TextureViewDescription, loc := #caller_location) -> (view: Texture) {
	if !_ensure_features({.BindlessTextures, .DirectStateAccess}, loc) { return }
	if tex.id == 0 {
		error(.InvalidTexture, loc = loc)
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

	view.handle = gl.GetTextureHandleARB(view.id)
	gl.MakeTextureHandleResidentARB(view.handle)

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