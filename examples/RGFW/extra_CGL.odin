package RGFW

// Implementation of 'OpenGL_ContextProcedure' in RGFW
OpenGL_ContextProcedure :: proc(cmd: gpu.OpenGL_ContextProcedure_Command, value: ..gpu.OpenGL_ContextProcedure_Value) -> (res: gpu.OpenGL_ContextProcedure_Value) {
    switch cmd {

    case .GetProcessAddress:
        res.procedure = getProcAddress_OpenGL(value[0].name)

    case .MakeCurrentWindow:
        window_makeCurrentWindow_OpenGL(cast(^window)value[0].window)

    case .window_swapInterval:
        window_swapInterval_OpenGL(cast(^window)value[0].window, value[1].swap_interval)

    case .window_swapBuffers:
        window_swapBuffers_OpenGL(cast(^window)value[0].window)

    case .GetCurrentContext:
        res.ctx = getCurrentContext_OpenGL()

    case .window_getContext:
        res.ctx = glContext_getSourceContext(window_getContext_OpenGL(cast(^window)value[0].window))
    }

    return
}


import gpu "../../ContemporaneoGL"