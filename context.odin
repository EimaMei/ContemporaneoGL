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
		
		/* A dummy VAO is required for OpenGL 3.0+. Gets destroyed when context is also destroyed. */
		dummy_vao: u32,
		/* Current shader program. */
		current_program: u32,
		/* Current SSBO/IBO/DIC buffer. */
		current: [BufferType]u32,
	},
}

/* User-specified options that describe 1) how the context should be created and 2) how certain behavior as well as features
 * should be handled. */
Context_Description :: struct #all_or_none {
	/* See type documentation. Used internally for loading neccesary. OpenGL procedures. _Cannot_ be nil. */
	get_proc_address: Proc_GetProcAddress,
	/* See type documentation. Used for drawing on multiple windows. Can be nil. */
	make_current_window: Proc_MakeCurrentContext,
	/* Raw pointer that represents a window. Used in conjuction with 'make_current_window'. Can be nil. */
	current_window: rawptr,

	/* See type documentation. Can be nil. */
	flags: Context_Flags,
	/* User-specified logger for when there is an error. Can be nil. */
	logger: runtime.Logger,

	/* Disable certain OpenGL from being utilized, even if the context supports it. */
	opengl_features_to_exclude: OpenGL_Features
}

/* Fills out the 'Context_Description' structure with defaults except for the members that cannot be empty. */
Context_Description_default :: #force_inline proc(desc: ^Context_Description,
                                                  get_proc_address: Proc_GetProcAddress) {
	desc^ = {
		get_proc_address = get_proc_address,
		make_current_window = nil,
		current_window = nil,

		flags = {},
		logger = {},

		opengl_features_to_exclude = {}
	}
}

/* Takes a C-string input and returns a pointer to an OpenGL procedure. */
Proc_GetProcAddress :: #type proc (procname: cstring) -> rawptr
/* Binds the OpenGL context to the specified window. */
Proc_MakeCurrentContext :: #type proc (window: rawptr)


/* Optional features to enable specific, miscellaneous behavior like debugging. */
Context_Flags :: bit_set[Context_Flag]

Context_Flag :: enum {
	/* Enables OpenGL 4.3's 'DebugMessageCallback' debugging feature. Mildly useful for debugging. */
	OpenGL_DebugCallback,
	/* When an error occurs in the library (as opposed to a warning), the program panics. */
	DebugPanicOnError,

	/* Enable sRGB via base OpenGL. */
	sRGB,
}

/* A set of OpenGL procedures or extensions used (or planned to be used) by the library. */
OpenGL_Features :: bit_set[OpenGL_Feature]

OpenGL_Feature :: enum {
	BufferStorage,
	DirectStateAccess,
	ShaderStorage,
	PolygonOffsetClamp,
	DebugCallback,
	TexStorage2D,
	BindlessTextures,
	SPIRV,
	Semaphores,
	ShaderInt64,
	NV_gpu_shader5,
}


/* Creates the CGL context. Has to only be called once. */
createContext :: proc(desc: Context_Description, loc := #caller_location) {
	assert(desc.get_proc_address != nil, loc = loc)
	ctx.desc = desc

	if ctx.make_current_window != nil {
		assert(ctx.current_window != nil, loc = loc)
		ctx.make_current_window(ctx.current_window)
	}
	
	{
		set_proc_address :: proc(p: rawptr, name: cstring) {
			(cast(^rawptr)p)^ = ctx.get_proc_address(name)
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

		gl.load_up_to(**ctx.info.version, set_proc_address)

		features: OpenGL_Features
		switch x := ctx.info.version[0]*10 + ctx.info.version[1]; {
			case x >= 46: features |= {.PolygonOffsetClamp, .SPIRV};    fallthrough
			case x >= 45: features |= {.DirectStateAccess};             fallthrough
			case x >= 44: features |= {.BufferStorage};                 fallthrough
			case x >= 43: features |= {.ShaderStorage, .DebugCallback}; fallthrough
			case x >= 42: features |= {.TexStorage2D};                  fallthrough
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
			"NV_gpu_shader5" = .NV_gpu_shader5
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

	if .OpenGL_DebugCallback in ctx.flags {
		if .DebugCallback not_in ctx.features {
			ctx.flags &= ~{.OpenGL_DebugCallback}
			error(.MissingFeature, loc)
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
			error(.MissingFeature, loc)
		}
	}
	else {
		gl.Disable(gl.FRAMEBUFFER_SRGB)
	}

	gl.CreateVertexArrays(1, &ctx.dummy_vao)
	gl.BindVertexArray(ctx.dummy_vao)

	depth_stencil: DepthStencilDescription
	depthStencilDescription_default(&depth_stencil)
	setDepthStencilState(depth_stencil)

	blend: BlendDescription
	BlendDescription_default(&blend)
	setBlendState(blend)
}

/* Destroys the CGL context. Has to only be called once. */
destroyContext :: proc() {
	gl.DeleteVertexArrays(1, &ctx.dummy_vao)
	ctx = {}
}

context_hasFeature :: #force_inline proc "contextless" (feature: OpenGL_Feature) -> bool {
	return feature in ctx.features
}

context_isEnabled_sRGB :: #force_inline proc "contextless" () -> bool {
	return .sRGB in ctx.flags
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

	/* Pipeline creation failed due to shader compilation errors. */
	PipelineCreation_FailedProgram,
	/* User-specified sample count does not correspond to the OpenGL context's sample count. This indicates an OpenGL
	 * context which has created a framebuffer with a wrong amount of sample buffers. */
	PipelineCreation_WrongSampleCount,
	/* User-specified depth & stencil format does not correspond to the OpenGL context's sample count. This indicates an
	 * OpenGL context which has created a framebuffer with the wrong format. */
	PipelineCreation_WrongDepthStencilFormat,

	/* TODO */
	UnspecifiedTextureFormat,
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
log :: proc(info: Log, loc: runtime.Source_Code_Location) {
	context.logger = ctx.logger

	switch type in info {
	case Error:
		if .DebugPanicOnError not_in ctx.flags {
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


import "base:runtime"
import log_pkg "core:log"
import gl "vendor:OpenGL"