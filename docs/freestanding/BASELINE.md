# Blood Freestanding · Sprint 0

Origin: anomalyco/blood, branch dev, commit 418ee6e632aeb8317a7f6f9a9bea5c19c674546c.
Fork: melkyfb/blood. The develop branch starts from the same revision.
MIT license, Copyright (c) 2026 Anomaly. Preserve LICENSE, THIRD-PARTY-NOTICES.md and UNICODE-LICENSE.txt.

Local environment: Pop!_OS 26.04 x86-64, Blood 0.0.28 (#de7e0ab5),
LLVM 21.1.8 (llvm-link, llvm-dis, opt, llc and Clang), GNU binutils, Git, Bash, awk and sed.
The installed compiler produces the prototype IR. See [results](audit/baseline-test-results.md).

For future fork contributions, follow the [English language policy](LANGUAGE.md).

## Reproduce at the fork root

```sh
export PATH="/usr/lib/llvm-21/bin:$PATH"  # adjust for the local installation
export BLOOD_CC="$HOME/.local/blood/blood-clang"  # or clang on PATH
tools/freestanding/build
readelf -h -lW kernel.elf
objdump -d kernel.elf
tools/freestanding/test
sh tools/freestanding/audit.sh 418ee6e632aeb8317a7f6f9a9bea5c19c674546c > /tmp/blood-deps.txt
```

The build accepts the Blood source, ELF output and GNU ld script, in that order.
It also generates the Blood function object file with the .o suffix. The example
returns 66 to the entry routine, which writes B to debug port 0xe9 and halts.
It requires a loader that sets up long mode at privilege level zero and maps
both PT_LOAD segments at the specified addresses, zeroing BSS.
Do not run it as a Linux process. The test below uses the QEMU loader.

## ADR 001 · Experimental proposal

Temporarily use the output of blood build --emit ir to validate the
ELF contract before changing TargetSpec. The entry accepts a file
with `namespace kernel` and `pub fn main() -> u8`. Integer helper
functions and simple branches are supported. See `examples/bare-metal/functions.blood`,
which computes D with two private functions. The calls may be eliminated by O2.

The driver links application modules with llvm-link, adds a bridge
from SysV to fastcc, internalizes symbols and eliminates unreachable definitions.
After promoting local variables to registers, it checks dependencies
before O2. It applies noredzone to every function and asks llc for a static
x86_64-unknown-none-elf object without SSE, MMX or x87.

Entry identification and conservative instruction validation still depend
on LLVM's textual format and Blood's naming convention.
Use only trusted sources. Operations involving traps, pointers and hosted
services may be rejected. The frontend still uses the Linux x86-64 profile.
The next step is to integrate a dedicated compiler profile.

## x86-64 execution test

With qemu-system-x86_64, SeaBIOS, GNU binutils and coreutils installed,
run `tools/freestanding/boot-test` from the root with BLOOD_CC configured
as for the build. For an installation extracted outside the system,
QEMU_DATA points to share/qemu and QEMU_BIOS to the bios-256k.bin file.

QEMU loads the ELF64 segments using the loader device.
The firmware boots a test Multiboot ELF32 at 1 MiB. It constructs page
tables for the first 4 MiB, enables long mode and jumps to
0x200000. This address is fixed and applies to the default script. The
temporary mapping allows writes and execution, without per-segment page protection.
This test does not validate Limine, UEFI or standalone boot on hardware.

Each run must write exactly one byte to port 0xe9. The test stops the VM
after four seconds because the program ends in HLT.
An early exit or an incorrect byte fails the test.

## Experimental BIOS disk

The second boot path uses only a virtual IDE disk and SeaBIOS.
It requires Python 3, GNU as and ld. The output must be a new file.

```sh
tools/freestanding/build
tools/freestanding/disk kernel.elf kernel.img
qemu-system-x86_64 -accel tcg -m 64M -nodefaults -display none -nic none \
    -boot c -drive file=kernel.img,format=raw,if=ide -debugcon stdio
```

The console displays B and the guest remains in HLT. Use Ctrl+C to exit.
The first sector reads 64 sectors through INT 13h, enables A20 and enters
protected mode. It copies both segments to p_paddr, zero-fills the remainder up to
p_memsz, sets up paging and enters long mode. The jump uses e_entry.
The automated test also covers an ELF linked at 0x280000.

Use only locally generated images that remain unmodified. Validation
takes place during disk construction, and the boot sector trusts the bytes it reads.
The format accepts up to 32 KiB of ELF and two ordered PT_LOAD segments,
RX and RW between 2 and 4 MiB, with identical physical and virtual addresses.
Initial paging is RWX. The image is for VM testing, without UEFI or Limine support.

## Direct ELF output from the fork compiler

At the repository root, with the dependencies in the reproduction section,
compile the fork and make the link driver available on PATH.

```sh
blood build --dev blood.drive.main -o "$PWD/.git/blood-fs"
export BLOOD_FS_COMPILER="$PWD/.git/blood-fs"
export PATH="$PWD/tools/freestanding:$PATH"
export BLOOD_STD_STORE=0
```

In a standalone package defining an infallible `main() -> u8` entry,
use one of these commands.

```sh
"$BLOOD_FS_COMPILER" build --target freestanding-x64 -o kernel.elf
"$BLOOD_FS_COMPILER" build --target x86_64-unknown-none-elf --json -o kernel.elf
BLOOD_FS_LD_SCRIPT=custom.ld "$BLOOD_FS_COMPILER" build --target freestanding-x64 -o custom.elf
```

The compiler uses a temporary directory for the IR and invokes blood-freestanding-ld
through PATH with separate arguments. Keep start.S, kernel.ld and x86_64.ll alongside
the driver. It depends on Bash, LLVM, Clang, GNU binutils and coreutils on the host.
The output is published only after linking, by renaming within the same file
system. The ELF is an image for bare-metal loading. Do not run it as a
Linux process. Direct mode generates only the ELF. To obtain the object file as
well, use tools/freestanding/build. The direct path is release-only and does not
accept --dev, libraries, sanitizers or custom optimization options.

## Experimental export from the fork compiler

From the fork root, with the LLVM tools on PATH and BLOOD_CC
configured, build the compiler and validate the examples without a standard library.

```sh
blood build --dev blood.drive.main -o "$PWD/.git/blood-fs"
export BLOOD_FS_COMPILER="$PWD/.git/blood-fs"
export BLOOD_STD_STORE=0
tools/freestanding/compiler-test
tools/freestanding/build examples/bare-metal/functions.blood functions.elf
tools/freestanding/boot-test
```

In a Blood package with an infallible entry and u8 return type, the command
`"$BLOOD_FS_COMPILER" build --target freestanding-x64 --emit ir -o ir`
also accepts the name x86_64-unknown-none-elf. Use a new directory.
The compiler resolves the entry symbol through the ABI and exports the
blood_entry bridge alongside the application modules. The manifest has
version blood.freestanding.ir.v1. The driver consumes these modules directly.
Without BLOOD_FS_COMPILER, it uses the path compatible with the published release.

The query profile for types and conditional selection remains Linux
SysV x86-64. The exported modules use the bare-metal triple and noredzone.
Use only the [x86 services](../../freestanding/README.md) for hardware FFI.
Avoid OS conditionals, host calls and modules requiring
the runtime. Dependency checking and final linking still belong to
the blood-freestanding-ld driver. Export mode does not execute these steps.

## Synchronization with anomalyco/blood

The first update incorporates dev through b9ec6af1e4807c8de00e032aa578545a73744a26.
The local hook at .git/hooks/pre-commit corresponds to tools/freestanding/hooks/pre-commit.
It requires network access, fetches upstream/dev and checks whether HEAD or
one of the merge parents contains that revision. When dev advances, integrate on
a synchronization branch with `git merge --no-ff --no-commit upstream/dev`, validate
and finish with `git commit`. The hook does not modify the index. A new clone
does not install hooks automatically.
