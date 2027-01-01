# Local baseline results

Blood 0.0.28 compiled unmodified upstream using
`blood build --dev blood.drive.main -o .git/blood-new`.
The executable reported Blood 0.0.29, store vintage 0a10e4f8.

- `blood test compiler/codegen/target_profile_tests.blood` passed 3 of 3.
- `blood test compiler/drive_core/target_tests.blood compiler/drive/build/targets_tests.blood`
  passed 39 of 39. The first run failed a WebAssembly test because wasm-ld
  was missing from PATH. The repeat used LLD 23.1.8 from stable Rust
  in lib/rustlib/x86_64-unknown-linux-gnu/bin/gcc-ld.
- `tools/freestanding/test` passed with 0.0.28. It verified the relocatable object,
  static x86-64 ELF64, entry, segments, symbols, values 66 and 67 in the
  disassembly, and rejection of an environment dependency.

The complete test suite and remote workflow had not yet been validated.

The same test passed with the rebuilt 0.0.29 compiler after generating the
corresponding standard library (393 files). Without it, the negative test
failed prematurely when resolving std.sys.Env.

```sh
.git/blood-new build --std-store .git/std-store
mkdir -p .git/bin
ln -sf ../blood-new .git/bin/blood
PATH="$PWD/.git/bin:$PATH" BLOOD_STD_STORE="$PWD/.git/std-store" tools/freestanding/test
```

The tools/freestanding/boot-test test passed in QEMU 10.2.1 with TCG,
SeaBIOS and Blood 0.0.28. The two images produced B and C, respectively,
on port 0xe9 after changing the return value from 66 to 67.
