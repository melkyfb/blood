# Freestanding x86-64 target

The compiler exports a typed entry bridge for an infallible Blood main
returning u8. The target linker emits a static ELF64 executable with no
hosted runtime. The default entry assumes long mode, a mapped image and
zeroed BSS. It aligns the stack, calls blood_entry, writes the result to
debug port 0xe9 and halts. The QEMU test trampoline maps the first 4 MiB.

The workspace contains unsigned casts, bounded integer and address helpers
and x86 instruction bindings for CPU, port I/O, MMIO and atomics. Callers
supply valid addresses and the required privilege level. The target does
not install interrupt handlers or configure devices.

See the [build instructions](../docs/freestanding/BASELINE.md).
Run tools/freestanding/test and tools/freestanding/boot-test with the
release compiler. With BLOOD_FS_COMPILER set to the absolute path of the
fork binary and BLOOD_STD_STORE=0, run tools/freestanding/compiler-test,
tools/freestanding/abi-test and tools/freestanding/boot-test.

The [HematoOS prototype](https://github.com/melkyfb/HematoOS/tree/feature/blood-x64-prototype/platform/native/x86_64)
owns its boot disk, kernel entry, user ABI, drivers and system tests.
It is an independent consumer of the target.
