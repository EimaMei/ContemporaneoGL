# ContemporaneoGL (CGL)
CGL is a low-level graphics library that takes heavy inspiration from ["No Graphics API"](https://sebastianaaltonen.com/blog/no-graphics-api/) by Sebastian Aaltonen.
The main point of the project is to study cutting-edge (contemporary) GPU programming techniques and to learn they can be implemented in pre-existing APIs, even in one like
OpenGL, which has suffered decades of technical debt. 

# Differences between this and other "No Graphics API" projects
## 1. Written in OpenGL, not Vulkan
CGL uses OpenGL 4.5+ (and extensions) to implement a modern GPU API rather than the typical Vulkan 1.3+. This has its own advantages and disadvantages.

On the one hand, certain concepts such as swapchains or memory pointers don't translate adequately into OpenGL while others have to be completely omitted (semaphores, queue & commands, etc).
Not to mention how any functionality related to window framebuffer is compromised or even heavily limited due to the "OpenGL-context-creation" API separately existing.

On the other, these exact abstractions genuinely make GPU programming much simpler to grasp and master as OpenGL essentially leaves you the bare essentials to tinker with. In reality, CGL takes
better advantage of the abstractions compared to OpenGL as its vomit-inducing features (VAOs, buffers, binding, etc), which have individually complicated the API in their own ways, have been
completely removed or dramatically improved. Given that someone is completely new to GPU programming, I would wager they would have a significantly easier time (and, honestly, more productive, too)
learning how to do it properly with CGL rather than regular OpenGL or even Vulkan. Consider how many online learning resources there are which claim to teach "modern OpenGL" but end up writing
OpenGL 3 style code.

## 2. Low-level, delimited focus
[no allocators]

## 3. Relatively lightweight
[Odin, not C++]
