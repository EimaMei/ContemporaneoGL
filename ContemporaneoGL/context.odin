#+feature dynamic-literals
package ContemporaneoGL


/* The CGL context. Can be publicly accessed through '<package name>.ctx'. */
ctx: struct {
	/* See type documentation. Can be modified. */
	using desc: Context_Description,

	/* Information about the OpenGL context, the GPU, etc */
	info: struct {
		/* Name of the OpenGL vendor as well as the GPU. */
		vendor, gpu: string,
		/* Currently loaded OpenGL version. */
		version: [2]int,

		/* Maximum amount of texture slots that a GPU has, irrespective of bindless textures. */
		texture_slot_count: int,
		/* Expected alignment for GPU memory/SSBOs. */
		alignment: int,

		/* All of the features that this context possess, irrespective of excluded features.*/
		all_features: OpenGL_Features,
	},

	/* Private variables that shouldn't be modified by the end-user under normal circumstances. */
	using _private: struct {
		/* Festures used (equivalent to 'all_features & ~excluded_features'). */
		features: OpenGL_Features,
		/* Currently bound swapchain.  */
		current_swapchain: ^Swapchain,
		initial_viewport: [4]i32,
	},
}

/* User-specified options that describe 1) how the context should be created and 2) how certain behavior as well as features
 * should be handled. */
Context_Description :: struct #all_or_none {
	/* See type documentation. */
	opengl_context_proc: OpenGL_ContextProcedure,

	/* See type documentation. Can be nil. */
	flags: Context_Flags,
	/* User-specified logger for when there is an error. Can be nil. */
	logger: runtime.Logger,

	/* Disable certain OpenGL from being utilized, even if the context supports it. */
	opengl_features_to_exclude: OpenGL_Features
}

Context_Description_default :: #force_inline proc(desc: ^Context_Description,
                                                  context_proc: OpenGL_ContextProcedure,
                                                  flags := Context_FlagsDebug,
                                                  logger := context.logger,
                                                  opengl_features_to_exclude := OpenGL_Features{}
                                                  ) {
	desc^ = {
		opengl_context_proc = context_proc,

		flags = flags,
		logger = logger,

		opengl_features_to_exclude = opengl_features_to_exclude
	}
}

/* Takes a C-string input and returns a pointer to an OpenGL procedure. */
Proc_GetProcAddress :: #type proc (procname: cstring) -> rawptr
/* Binds the OpenGL context to the specified window. */
Proc_MakeCurrentContext :: #type proc (window: rawptr)


/* Optional features to enable specific, miscellaneous behavior like debugging. */
Context_Flags :: bit_set[Context_Flag]

Context_Flag :: enum {
	/* Enables obnoxious validation for certain library calls. Might decrease performance or make the program panic if
	 * incorrect behavior is caught. */
	Debug_PedanticValidation,
	/* Enables OpenGL 4.3's 'DebugMessageCallback' feature. Mildly useful for debugging. */
	Debug_OpenGLCallback,
	/* When an error occurs in the library (as opposed to a warning), the program panics. */
	Debug_PanicOnError,

	/* Enable sRGB via base OpenGL. */
	sRGB,
}

/* TODO */
Context_FlagsDebug :: Context_Flags{.Debug_PedanticValidation, .Debug_OpenGLCallback, .Debug_PanicOnError}

/* A set of OpenGL procedures or extensions used (or planned to be used) by the library. */
OpenGL_Features :: bit_set[OpenGL_Feature]

OpenGL_Feature :: enum {
	BufferStorage,
	DirectStateAccess,
	ShaderStorage,
	PolygonOffsetClamp,
	DebugCallback,
	TexStorage,
	BindlessTextures,
	SPIRV,
	Semaphores,
	ShaderInt64,
	NV_gpu_shader5,
	Texture_SBC3
}

/* Creates the CGL context. Has to only be called once. */
createContext :: proc(desc: Context_Description, loc := #caller_location) {
	assert(desc.opengl_context_proc != nil, "You must provide an OpenGL context procedure in order for the library to function.", loc)
	ctx.desc = desc

	{
		set_proc_address :: proc(p: rawptr, name: cstring) {
			(cast(^rawptr)p)^ = ctx.opengl_context_proc(.GetProcessAddress, {name = name}).procedure
		}
		gl.load_1_0(set_proc_address)

		x: i32
		version: [2]i32

		gl.GetIntegerv(gl.MAJOR_VERSION, &version[0])
		gl.GetIntegerv(gl.MINOR_VERSION, &version[1])
		ctx.info.version = cast([2]int)version

		gl.GetIntegerv(gl.MAX_TEXTURE_IMAGE_UNITS, &x)
		ctx.info.texture_slot_count = cast(int)x

		gl.GetIntegerv(gl.SHADER_STORAGE_BUFFER_OFFSET_ALIGNMENT, &x)
		ctx.info.alignment = cast(int)x

		ctx.info.vendor = cast(string)gl.GetString(gl.VENDOR)
		ctx.info.gpu = cast(string)gl.GetString(gl.RENDERER)

		gl.GetIntegerv(gl.VIEWPORT, &ctx.initial_viewport[0])

		gl.load_up_to(**ctx.info.version, set_proc_address)

		features: OpenGL_Features
		switch x := ctx.info.version[0]*10 + ctx.info.version[1]; {
			case x >= 46: features |= {.PolygonOffsetClamp, .SPIRV};    fallthrough
			case x >= 45: features |= {.DirectStateAccess};             fallthrough
			case x >= 44: features |= {.BufferStorage};                 fallthrough
			case x >= 43: features |= {.ShaderStorage, .DebugCallback}; fallthrough
			case x >= 42: features |= {.TexStorage};                    fallthrough
			case:
				if x < 45 {
					warning(.OpenGL_LowVersion, loc)
				}
		}

		context.allocator = context.temp_allocator
		extension_LUT := map[string]OpenGL_Feature{
			"GL_ARB_bindless_texture" = .BindlessTextures,
			"GL_EXT_semaphore_fd" = .Semaphores,
			"GL_ARB_gl_spirv" = .SPIRV,
			"GL_ARB_gpu_shader_int64" = .ShaderInt64,
			"NV_gpu_shader5" = .NV_gpu_shader5,
			"GL_EXT_texture_compression_s3tc" = .Texture_SBC3,
		}

		extension_count: i32
		gl.GetIntegerv(gl.NUM_EXTENSIONS, &extension_count)

		for i in 0..<extension_count {
			if res, is_ok := extension_LUT[cast(string)gl.GetStringi(gl.EXTENSIONS, cast(u32)i)]; is_ok {
				features |= {res}
			}
		}

		if .NV_gpu_shader5 in ctx.features {
			features |= {.ShaderInt64}
		}

		// NOTE(EimaMei): I don't trust Intel GPUs that claim bindless textures, yet can't muster a 64-bit integer.
		if .BindlessTextures in ctx.features && .ShaderInt64 not_in ctx.features {
			features &= ~{.BindlessTextures}
		}

		ctx.info.all_features = features
		ctx.features = ctx.info.all_features & ~ctx.opengl_features_to_exclude
	}

	if .Debug_OpenGLCallback in ctx.flags {
		if .DebugCallback not_in ctx.features {
			ctx.flags &= ~{.Debug_OpenGLCallback}
			warning(.MissingFeature, loc)
		}
		else {
			gl.Enable(gl.DEBUG_OUTPUT)
			gl.Enable(gl.DEBUG_OUTPUT_SYNCHRONOUS)
			gl.DebugMessageCallback(debug_callback, nil)

			debug_callback :: proc "c" (source, type: u32,
										id: u32,
										severity: u32,
										length: i32,
										message: cstring,
										userParam: rawptr) {
				data: log_pkg.File_Console_Logger_Data
				data.file_handle = nil
				data.ident = "glDebugMessageCallback"

				context = runtime.default_context()
				context.logger = {log_pkg.console_logger_proc, &data, .Debug, log_pkg.Default_Console_Logger_Opts}

				switch type {
				case gl.DEBUG_TYPE_ERROR: log_pkg.errorf("%v (severity = %v): %s", cast(gl.GL_Enum)source, cast(gl.GL_Enum)severity, message); return
				}

				switch severity {
				case gl.DEBUG_SEVERITY_HIGH: log_pkg.errorf("%v (type = %v): %s", cast(gl.GL_Enum)source, cast(gl.GL_Enum)type, message); return
				case gl.DEBUG_SEVERITY_MEDIUM: log_pkg.warnf("%v (type = %v): %s", cast(gl.GL_Enum)source, cast(gl.GL_Enum)type, message); return
				case gl.DEBUG_SEVERITY_LOW: log_pkg.warnf("%v (type = %v): %s", cast(gl.GL_Enum)source, cast(gl.GL_Enum)type, message); return
				}

				log_pkg.infof("%v (severity = %v, type = %v): %s", cast(gl.GL_Enum)source, cast(gl.GL_Enum)severity, cast(gl.GL_Enum)type, message)
			}
		}
	}
	else if .DebugCallback in ctx.features {
		gl.Disable(gl.DEBUG_OUTPUT)
		gl.DebugMessageCallback(nil, nil)
	}

	if .sRGB in ctx.flags {
		gl.Enable(gl.FRAMEBUFFER_SRGB)

		if !gl.IsEnabled(gl.FRAMEBUFFER_SRGB) {
			ctx.flags &= ~{.sRGB}
			warning(.MissingFeature, loc)
		}
	}
	else {
		gl.Disable(gl.FRAMEBUFFER_SRGB)
	}

	depth_stencil: DepthStencil_Description
	DepthStencil_Description_default(&depth_stencil)
	setDepthStencilState(depth_stencil)

	blend: Blend_Description
	Blend_Description_default(&blend)
	setBlendState(blend)
}

context_hasFeature :: #force_inline proc (feature: OpenGL_Feature) -> bool {
	return feature in ctx.features
}

context_isEnabled :: #force_inline proc (flag: Context_Flag) -> bool {
	return flag in ctx.flags
}


/* Log types for the library. Additional information about an error/warning (aside from its name and documentation) can
 * be found at the location where it appeared. */
Log :: union {
	/* See type documentation. */
	Error,
	/* See type documentation. Warnings are very infrequent, most notably used for notifying that an 'unimportant'
	 * feature (in the context of the procedure) is missing. */
	Warning
}

/* An error is a severe issue that forces an early exit of the procedure. */
Error :: enum i32 {
	/* Context does not support this procedure due to insufficient features. */
	Unsupported,
	/* Bad offset provided when copying memory. */
	InvalidOffset,
	/* Bad count when creating texture view. */
	InvalidCount,
	/* Generic invalid argument (e.g, 'nil' when it should be a valid pointer, an invalid pointer, etc) */
	InvalidArgument,
	/* Out of memory. */
	OutOfMemory,

	/* TODO */
	SwapchainCreation_WrongBufferCount,

	/* Pipeline creation failed due to shader compilation errors. */
	PipelineCreation_FailedProgram,
	/* User-specified sample count does not correspond to the OpenGL context's sample count. This indicates an OpenGL
	 * context which has created a framebuffer with a wrong amount of sample buffers. */
	PipelineCreation_WrongSampleCount,
	/* User-specified depth & stencil format does not correspond to the OpenGL context's sample count. This indicates an
	 * OpenGL context which has created a framebuffer with the wrong format. */
	PipelineCreation_WrongDepthStencilFormat,

	/* TODO */
	UnspecifiedTexture_Format,
	/* An invalid texture was provided in the context of the procedure (be it an invalid texture, a texture ID '0', etc) */
	InvalidTexture,

}

/* A warning is an issue that, while a problem, isn't severe enough to end the entire procedure. Therefore, it silently
 * fails while the rest of the procedure is executed without further ramifications */
Warning :: enum i32 {
	/* An unimportant feature specified by the user is missing. */
	MissingFeature,
	/* CGL context has been created with an OpenGL context that's lower than OpenGL 4.5. It's highly unlikely that the
	 * library will function at all. */
	OpenGL_LowVersion
}

/* Emits a log_pkg. */
log :: proc(info: Log, loc: runtime.Source_Code_Location, additional: any = "") {
	context.logger = ctx.logger

	switch type in info {
	case Error:
		if .Debug_PanicOnError not_in ctx.flags {
			log_pkg.error("Error:", type, location = loc)
		}
		else {
			log_pkg.panic("Error:", type, location = loc)
		}


	case Warning:
		log_pkg.warn("Warning:", type, location = loc)
	}
}

/* Emits an error. */
error :: log

/* Emits a warning. */
warning :: log


/* TODO */
OpenGL_ContextProcedure :: #type proc(cmd: OpenGL_ContextProcedure_Command, value: ..OpenGL_ContextProcedure_Value) -> (res: OpenGL_ContextProcedure_Value)

/* TODO */
OpenGL_ContextProcedure_Command :: enum {
	/*
		GetProcessAddress :: proc(name: cstring) -> rawptr

		(Mandatory) Returns the address of an OpenGL procedure. Takes a C-string, returns nil if the procedure isn't supported.
	*/
	GetProcessAddress,
	/*
		MakeCurrentWindow :: proc(win: rawptr)

		(Mandatory) Changes the current OpenGL context to that of the window's. If 'win' is nil, current OpenGL context
		is set to nil too.
	*/
	MakeCurrentWindow,
	/* TODO | debug */
	GetCurrentContext,

	/* TODO */
	window_swapInterval,
	/* TODO */
	window_swapBuffers,
	/* TODO | debug */
	window_getContext,
}

/* TODO */
OpenGL_ContextProcedure_Value :: struct #raw_union {
	name: cstring,
	window: rawptr,
	ctx: rawptr,
	procedure: rawptr,
	swap_interval: i32,
}


import "base:runtime"
import log_pkg "core:log"
import gl "vendor:OpenGL"