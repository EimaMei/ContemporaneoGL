package ContemporaneoGL


Fence :: struct {
	sync: gl.sync_t,
}

/* Creates a fence object. */
createFence :: proc() -> (res: Fence) {
	res.sync = gl.FenceSync(gl.SYNC_GPU_COMMANDS_COMPLETE, 0)
	return
}

/* Destroys a fence object. */
destroyFence :: proc(fence: Fence) {
	gl.DeleteSync(fence.sync)
}

/* Stalls the program until the fence is signaled or the timeout (in nanoseconds) expires. '-1' timeout means infinite. */
fence_wait :: proc(fence: Fence, timeout: i64 = -1) {
	timeout := timeout
	if timeout == -1 {
		timeout = transmute(i64)cast(u64)gl.TIMEOUT_IGNORED
	}

	for {
		result := gl.ClientWaitSync(fence.sync, gl.SYNC_FLUSH_COMMANDS_BIT, cast(u64)timeout)
		if result != gl.TIMEOUT_EXPIRED { break }
	}
}

/* Returns true if the fence has been signaled. */
fence_poll :: proc(fence: Fence) -> bool {
	result := gl.ClientWaitSync(fence.sync, gl.SYNC_FLUSH_COMMANDS_BIT, 0)
	return result == gl.ALREADY_SIGNALED || result == gl.CONDITION_SATISFIED
}

import gl "vendor:OpenGL"