# Runtime

compiler/llvm/runtime/libc.blood calls malloc. The allocator in
runtime/freestanding.blood has wasm32 tests and uses linear memory.
The example excludes both and does not require a heap. Trap calls or
memory helpers will require dedicated implementations before support expands.
