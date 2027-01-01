# ContemporaneoGL (CGL)
CGL is a low-level graphics library that takes heavy inspiration from ["No Graphics API"](https://sebastianaaltonen.com/blog/no-graphics-api/) by Sebastian Aaltonen.
The main point of the project is to study cutting-edge (contemporary) GPU programming techniques and to learn how they can
be implemented in pre-existing APIs, even in one like OpenGL, which has suffered from decades of technical debt and is
supposedly unfit for "modern" development.

# Barebones examples
NOTE: no comments; `/* ... */` indicates code relating to the window library.
```odin
import gpu "ContemporaneoGL"


main :: proc() {
	desc: gpu.Context_Description
	gpu.Context_Description_default(&desc, context_proc = /* ... */)
	gpu.createContext(desc)

	desc_swapchain: gpu.Swapchain_Description
	gpu.Swapchain_Description_default(&desc_swapchain, window = /* ... */)

	swapchain := gpu.createSwapchain(desc_swapchain)
	defer gpu.destroySwapchain(swapchain)

	pipeline_desc: gpu.Rasterizer_Description
	gpu.Rasterizer_Description_default(&pipeline_desc)

	pipeline := gpu.createPipeline(#load("shader_vertex.glsl"), #load("shader_pixel.glsl"), pipeline_desc)
	defer gpu.destroyPipeline(pipeline)

	Vertex :: struct #align(16) { pos: [3]f32 }
	vertices := []Vertex{
		{{ 0.5,  0.5, 0.0}},
		{{ 0.5, -0.5, 0.0}},
		{{-0.5, -0.5, 0.0}},
		{{-0.5,  0.5, 0.0}}
	}

	indices := []u8{ 0, 1, 3,  1, 2, 3 }

	mem_vertices := gpu.alloc(len(vertices) * size_of(vertices[0]))
	defer gpu.free(mem_vertices)

	mem_indices := gpu.alloc(len(indices) * size_of(indices[0]))
	defer gpu.free(mem_indices)

	gpu.copy(mem_vertices, raw_data(vertices), len(vertices) * size_of(vertices[0]))
	gpu.copy(mem_indices, raw_data(indices), len(indices) * size_of(indices[0]))

	gpu.bindMemory(mem_vertices, pipeline, "Vertices")

	for true {
		desc_render_target: gpu.RenderTarget_Description
		gpu.RenderTarget_Description_defaultColor(&desc_render_target, color = {0.2, 0.3, 0.3, 1})

		desc_render_pass: gpu.RenderPass_Description
		gpu.RenderPass_Description_default(&desc_render_pass, target_color = {desc_render_target})
		desc_render_pass.viewport.zw = {/* ... */, /* ... */}

		gpu.beginRenderPass(desc_render_pass); {
			defer gpu.endRenderPass()

			gpu.setPipeline(pipeline)
			gpu.drawIndexed(.Unsigned_8bit, mem_indices, len(indices))
		}

		gpu.swapchainPresent()
	}
}
```

# Differences between this and other "No Graphics API" projects
## 1. Written in OpenGL, not Vulkan
CGL uses OpenGL 4.5+ (and extensions) to implement a modern GPU API rather than the typical Vulkan 1.3+. This has its own
advantages and disadvantages.

On the one hand, certain concepts such as swapchains or GPU memory pointers don't translate adequately into OpenGL while others
have to be completely omitted (semaphores, queue & commands, etc). Not to mention how any functionality related to window
framebuffer is compromised or even heavily limited due to the "OpenGL-context-creation" API separately existing from the
base API with little in-between communication.

On the other, these exact abstractions genuinely make GPU programming much simpler to grasp and master as OpenGL essentially
leaves you the bare essentials to tinker with. In reality, CGL takes better advantage of said abstractions compared to
OpenGL as its vomit-inducing features (like VAOs) and general design have been either completely removed or dramatically
improved. Given that someone is completely new to GPU programming, I would wager they would have a significantly easier
time (and, honestly, more productive, too) learning how to do it properly with CGL rather than with regular OpenGL or
even Vulkan. Consider how many online learning resources there are which claim to teach "modern OpenGL" but end up displaying
OpenGL 3 style code.

## 2. Low-level, delimited focus
Despite being more high-level, CGL is still written as though it were a low-level systems API, meaning the design is based
on how the hardware truly functions and on how much OpenGL allows us to express it cleanly. As a result, any high-level
features like "allocators" or "better GLSL shaders" are not included in the base library as to not pollute it with newly
introduced huge dependencies or complicated logic. Why would a low-level systems API ship with a builtin allocator?

Speaking of dependencies, CGL only has to use `vendor:GL`, `base:runtime`, `base:intrinsics` and `core:log` (for the error
logs). It also doesn't rely on expensive or high-level programming concepts like on allocators, polymorphism, etc. You could
very easily implement CGL in a bare-bones language like C if you want to (I didn't because I don't want to write in C anymore).

# Examples

To compile individual examples:
1. enter the `examples` folder;
2. if on Windows, run `build EXAMPLE=<simple/intermediate/advanced>/<example name>`; if on Unix, run `make EXAMPLE=<simple/intermediate/advanced>/<example name>`.

# License (MIT License)
Copyright (c) 2026-2027 Eimantas Meištininkas

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.