# Blood Freestanding Core and x86-64

This workspace builds a small kernel without the hosted standard library.
Use the [fork toolchain](../docs/freestanding/BASELINE.md) on x86-64 Linux.
Run these commands from the repository root with Clang and LLVM on PATH.

```sh
blood build --dev blood.drive.main -o "$PWD/.git/blood-fs"
export BLOOD_FS_COMPILER="$PWD/.git/blood-fs"
export PATH="$PWD/tools/freestanding:$PATH"
export BLOOD_STD_STORE=0
(cd freestanding/demo && "$BLOOD_FS_COMPILER" build --offline --target freestanding-x64 -o ../../demo.elf)
tools/freestanding/disk demo.elf demo.img
tools/freestanding/hardware-test
```

Use a new disk image path. Run the guest in QEMU only. The demo assumes
ring 0, long mode, paging, no PCID, a page-aligned CR3 and a debug console
at port 0xe9. The console normally returns 233 on reads. The demo checks
STR (TSS selector 0x18), INT3 return, CR0, CR3, CPUID and the port value, then writes B and F through Blood.
The entry stub writes the return byte S and halts. The test repeats the
boot with a readback of zero and expects the error byte 4 instead of BFS.

## Portable Core

The core package has no FFI or heap dependency. The local std package exposes
only unsigned integer casts from the compiler. The test runner copies Core
into a separate hosted package for assertions so the guest stays independent.

| Module | Operations |
| --- | --- |
| core.align | Check power-of-two boundaries, test alignment and round down |
| core.bits | Extract bytes, set and clear bits, test a mask |
| core.endian | Construct 16-bit values and swap 16-bit or 32-bit words |
| core.math | Minimum, maximum and overflow-safe range containment |
| core.format | Format the low nibble as one uppercase ASCII hex digit |

## Hardware access

Declare the x86 package with `allow_ffi: true` and explicitly provide only
the services your code needs. See [demo/main.blood](demo/main.blood).
These services expose target-specific intrinsics through Blood's existing
extern service ABI. The target linker checks the full LLVM declaration
against [x86_64.ll](../tools/freestanding/x86_64.ll) before linking the
required definitions. LLVM inlines the instructions during optimization.
No new language syntax or compiler-wide intrinsic names are required.

| Service | Operations | Preconditions |
| --- | --- | --- |
| x86.Cpu | PAUSE, CPUID, RDTSC, LFENCE, SFENCE, MFENCE | Check CPU features. RDTSC is not serializing. Each CPUID accessor runs a separate query. |
| x86.Ring0 | INT3, STR, PIT tick counter, wait_irq, CLI, STI, HLT, read CR0/2/3/4, INVLPG | Requires kernel privilege. Configure IRQ gates and the interrupt controller before STI. HLT can resume. INVLPG affects the local CPU. |
| x86.Ports | IN and OUT with u8, u16 or u32 data and u16 port numbers | Requires port permissions and hardware that supports the selected width. |

The CPU and port instructions carry side effects and a compiler memory clobber. A memory
clobber does not replace a hardware fence. The service boundary expresses
intent and types. It cannot establish the current privilege level or prevent
faults. The kernel installs exception gates before entering Blood.

The tests execute byte I/O in QEMU and check all six I/O encodings in
disassembly. The example leaves interrupts masked. The remaining privileged
instructions need separate tests with a kernel that handles exceptions.

## Memory-mapped I/O

Provide `x86.Mmio` for volatile reads and writes of 8, 16, 32 or 64 bits.
Each call takes a mapped virtual address in bytes. Null and naturally
misaligned accesses trap before touching memory. Use
`core.address.register(base, size, offset, width)` to check the byte range
and alignment first. A zero result indicates failure. The caller must verify
the mapping, cache policy, permissions and device-specific register width.
Volatile operations provide no atomicity or hardware fence guarantees.
Use the ordering required by the device.

The hardware test builds `freestanding/edu` and packages it with `disk --edu`.
This optional BIOS path checks PCI 00:04.0 and maps the first page of EDU
BAR0 at virtual address 0x400000. Missing or incompatible hardware produces
`!` on the debug console. The guest tests all widths in scratch RAM at 3 MiB,
checks the EDU identity and writes two patterns to its 32-bit liveness
register. Each read must return the complement of the last write for the
guest to emit `EDU`. The default disk image uses the original identity map.

## Kernel descriptor tables

Before entering Blood, the ELF startup code installs its own GDT, reloads
CS (0x08), SS, DS and ES (0x10), then loads a 64-bit TSS (0x18).
RSP0 uses the boot stack. IST1 reserves a separate 8 KiB exception stack.
These structures serve the bootstrap processor only.

The IDT covers CPU vectors 0 through 31. A breakpoint (INT3) resumes at
the next instruction via IRETQ. Other exceptions emit an exclamation mark
and the raw vector byte to port 0xe9, then halt. Double faults switch to
IST1 so a broken kernel stack can still produce a diagnostic. Error codes
are left on the stack. The startup code leaves IF clear.
Configure the interrupt controller before enabling IRQ delivery.

## Legacy timer interrupts

The QEMU PC timer sample starts with IF clear. It calls
`x86.legacy.remap_masked()` to map the cascaded 8259 PICs to vectors 32–47
and mask all lines. Then `x86.legacy.start_timer()` programs PIT channel 0
in rate generator mode with divisor 11932 (about 100 Hz) and unmasks IRQ0.
These routines assume exclusive control of the legacy PICs and PIT.

`x86.Ring0.wait_irq()` executes STI, HLT and CLI together and returns with
IF clear. It can block indefinitely without a wake source. The IRQ0 handler
increments a bootstrap CPU counter before acknowledging the master PIC.
`x86.Ring0.pit_ticks()` reads this counter. The sample checks three successive
ticks, masks the master PIC again and emits PIT through the debug console.
The test checks delivery and acknowledgement, not elapsed time.

Keep other IRQs masked. Their gates handle PIC acknowledgement, including
spurious IRQ7 and IRQ15, but have no device drivers. The sample assumes a
single CPU and legacy PIC routing. It does not configure an APIC.

## Bootstrap physical frames

The default linker script reserves [0x3c0000, 0x400000) for a 64-frame
pool in the QEMU PC identity map. The memory sample uses volatile accesses
to touch each 4 KiB frame and verify reuse after exhaustion. This fixed
range assumes the test machine's RAM layout. A hardware port must obtain
usable extents from its boot memory map and exclude reserved regions.

The caller owns a 64-bit free bitmap per extent. Initialize it with ones
only for available frames. Save the one-bit token from `core.frames.first`,
check for zero, resolve the address, then replace the bitmap with
`core.frames.take` using the same snapshot. Return a live token to its
original bitmap with `core.frames.release`. The caller must serialize
updates, prevent stale token reuse and clear pages before sharing them.

## BIOS memory map

The disk loader queries INT 15h E820 before switching modes. It stores
the SMAP signature and a 32-bit count at 0x5000, followed by at most 64
24-byte records at 0x5008. Missing maps and excess records stop the boot.
The system sample uses x86.e820.usable to require containment in enabled
type 1 memory and reject overlapping reserved regions. This describes
firmware RAM only. The kernel must still exclude its own allocations.
The separate direct loader does not provide this BIOS handoff.

## Dynamic physical pages

Call x86.physical.init once on the BIOS boot CPU. The allocator tracks
up to 4096 distinct frames with state bytes at 0x6000 and a descending
address table in the retired BIOS ELF staging area at 0x10000. It searches
enabled E820 RAM above the 4 MiB identity map, including memory above 4 GiB,
and skips reserved overlays. Released frames are reused before the next
lower frame is selected. The 4096 MiB QEMU test requires the first mapped
frame to be above the 32-bit boundary. Zero indicates exhaustion of RAM
or tracking slots. A physical address is not a pointer until mapped.
Release only pages you own. Operations require exclusive access and do
not clear old contents.

## Virtual page window

With IF clear, x86.paging.init installs a 512-entry table at 0x8000 in
the BIOS directory. Only 4 KiB supervisor read/write mappings in the
6–8 MiB virtual window are accepted. Each physical allocation has at
most one mapping through this API. Unmap returns the physical address
and performs local INVLPG before release is possible. No SMP shootdown,
user mappings or address-space switching is provided. Startup checks CPUID
and enables EFER.NXE when supported. The directory entry marks the entire
window non-executable, including future heap extensions. Without NX, init
returns false and leaves the directory slot empty. The initial identity map
retains its original large-page permissions.
The system sample remaps one virtual address across two physical pages
and verifies that the first page retained its original contents.

## Freestanding heap

After physical and virtual initialization, call x86.heap.init with exclusive
access to the virtual window. Failure unwinds pages acquired by
that attempt. The heap starts at 16 KiB and grows by whole pages within
the 2 MiB window. The exclusive end is stored at 0x5610. A failed extension
releases only its new pages. Successful growth is retained for reuse. Call
allocate and release only after successful initialization, with IF clear
on the boot CPU. The heap is explicit and independent of hosted allocation.

Allocation returns a 16-byte-aligned address or zero. The maximum payload
is 2097136 bytes when sufficient frames are available. First fit splits free blocks and release coalesces adjacent
space. Only live allocation starts can be released. The caller must respect
bounds, initialize payloads and prevent use after free.

The system disk emits HEAPVMAP with 64 MiB and 8 MiB in QEMU. At 4 MiB
the sample expects no eligible frames and emits 2 after checking exhaustion.

## CPU discovery

The SMP sample reads the SeaBIOS RSDP, RSDT and MADT on the bootstrap
processor with interrupts disabled. It checks checksums and record bounds,
stores up to 64 distinct enabled xAPIC IDs at 0x5700 and releases temporary
NX mappings at 8 and 10 MiB. Zero indicates missing or unsupported tables.
This path assumes trusted PC firmware, 32-bit table addresses, tables up
to 64 KiB within individual 2 MiB windows and the default local APIC base.
It rejects x2APIC entries and address overrides.

After discovery, x86.apic.init verifies CPUID and IA32_APIC_BASE on the
bootstrap processor. It maps the local xAPIC at 8 MiB through the page
table at 0x9000, checks the hardware ID and enables the controller with
spurious vector 255. Keep interrupts disabled. This sample does not
install external APIC interrupt handlers or change the PIC routing.

The QEMU PC sample copies a SIPI trampoline to 0xa000 and sends directed
INIT and STARTUP IPIs. Each secondary CPU loads the shared page tables,
enters long mode and signals its own ID at 0x5800 before waiting with IF
clear. The bootstrap CPU checks every acknowledgement with a bounded wait.
This is a virtual-machine bring-up test. It assumes QEMU delivery timing
and homogeneous CPUs. Secondary CPUs have no external interrupt
handlers and must not call the heap or change page tables.

## Shared counter test

The bootstrap CPU releases the waiting CPUs through the start flag at
0x5900. Each CPU increments a shared counter 256 times under one spinlock,
then atomically increments a separate completion count. The guest reports
the CPU count only after checking the sum, completion count and final lock
state. Secondary CPUs call the compiled Blood entry on private stacks. The BSP
bit in IA32_APIC_BASE dispatches them directly to the shared Blood worker.
They record its result and halt after the test.

Use x86.Atomic only on naturally aligned 64-bit words in shared RAM. A
load uses acquire ordering, a store uses release ordering and fetch_add
returns the old value with acquire-release ordering. x86.lock returns
false after the supplied attempt budget. Only a successful owner may call
x86.unlock. The lock is non-recursive and does not mask interrupts.

Each secondary CPU indexes its own 12 KiB slot by MADT position. The
first page holds the private GDT, GDTR, TSS and emergency stack. The
remaining 8 KiB hold the normal stack. Each CPU loads TR and the shared
IDT, returns from INT3 and checks STR before acknowledging startup.

## Cooperative execution

core.scheduler.next selects a one-bit task from a 64-bit ready mask.
Each CPU in the SMP sample runs two stack contexts. Each context dispatches
two cooperative counters for 64 steps each. The worker yields only after
releasing its lock. The second context starts at blood_entry with role 1.
The primary context reads zero until completion, then 256 plus the returned
byte. Completed contexts cannot be resumed.

Vector 48 saves all general-purpose registers and the CPU interrupt frame.
GS points to per-CPU state and a private second stack within one 4 KiB page.
This kernel-only ABI reserves GS and excludes floating point, SIMD, user
mode, migration and separate address spaces.

## PIT preemption

The preempt sample remaps the legacy PIC, starts IRQ0 and opts into
timer-driven switching on the bootstrap CPU. The handler acknowledges
the PIC before changing stacks. A newly dispatched task inherits enabled
interrupts in this mode. stop_preemption disables interrupts before
clearing the local mode flag. The ordinary PIT sample retains its original
wake-only behavior. The preemption test exchanges signals between two
non-yielding Blood tasks and requires at least three ticks to complete.
Never allow preemption while holding a lock needed by another local task.

The integrated preemption fixture requires the SeaBIOS xAPIC configuration.
With one, four and eight CPUs the bootstrap tasks exchange signals on IRQ0.
Every secondary starts a cooperative peer, reports its first dispatch and
resumes it only after the bootstrap CPU confirms all peers have run. The
guest emits OK only after every secondary verifies its peer return value.
The boot test separately checks both stack words, carry flags and selected
caller-saved and callee-saved registers across two software switches.

## Local APIC clock

The dispatch fixture masks the legacy PIC and programs each xAPIC with
a periodic timer on vector 49 and a spurious gate on vector 63. Each CPU
counts interrupts at GS+40 and acknowledges the local controller. The
initial count is a QEMU test setting, without wall-clock calibration.

Each CPU exchanges two signals between its primary and secondary Blood
contexts at 0x20000 + 8 * APIC ID. Neither side yields. Completion requires
three or more local timer ticks and the expected peer return byte on every CPU.

## Task lifetime

The dispatch fixture owns 32 task records at 0x21000. A handle combines
a generation with a five-bit slot index. The owner creates a ready task,
starts it, publishes its handle to a CPU and checks the completed result
before recycling the record. The fixture uses a Blood worker that squares
its input. Creation is dynamic within a fixed pool. Call init once, before
distribution. Lifecycle changes require a single owner per record.
Ring0.rearm recycles a finished local stack only from the primary context
with IF clear. The stack retains its previous bytes and is kernel-only.

The dispatch fixture also fills a shared 32-entry FIFO. A single producer
publishes a complete batch and verifies pool exhaustion. Each CPU claims
one index with fetch_add and waits at a participation barrier. After that,
idle workers pull more tasks until the queue is empty. The producer checks
all 32 results after all workers finish. This is batch load balancing for
up to 32 CPUs. Running tasks stay on their original CPU.

## Address-space fixture

The single-CPU spaces disk reserves BIOS RAM at 0x40000–0x4afff.
Two CR3 roots share a supervisor identity map and one read-only user
code page at 0x400000. Virtual 0x401000 maps a different writable NX page
in each root. The test alternates between both roots and checks that each
retains its own value. The boot CR3 is restored after each operation.
These fixed roots are separate from the SMP and heap fixtures.

## Ring 3 test ABI

After x86.spaces.init, Ring0.user_probe runs a fixed assembly routine in
each root using IRETQ, a user stack and a private IDT. INT 0x80 with
RAX=0 returns the space ID. RAX=1 exits with the value in RDI. Unknown
numbers return -38. A TSS privilege stack handles entry into the kernel.

The probe checks CPL, writes its private data and attempts three forbidden
accesses. The page-fault handler checks the instruction address, CR2 and
error code for a kernel read, code write and read of the other private
frame through the supervisor alias. The probe must complete all three
checks before returning. UVM signals success for both roots. This is a
single-CPU test with trusted firmware and fixed code, not a loader or a
security boundary for arbitrary programs.

## Static user ELF profile

The process disk uses disk --user to put a length at 0x18ff8 and a second
ELF at 0x19000 in the BIOS staging area. The kernel must fit 36856 bytes
and the user file must fit 12288 bytes. The Blood loader requires ELF64
little-endian x86-64 ET_EXEC with an RX PT_LOAD at file offset 4096,
entry and virtual address 0x400000. It clears the rest of the 4 KiB page.
An optional second RW segment at 0x402000 uses file offset 8192. Each
spawn copies its initialized bytes and clears the remaining page, including
BSS. The stack and data are NX. No dynamic linking or relocations.

Set BLOOD_FS_USER=1 only for the program build. The linker then selects
program.ld, the Ring 3 entry stub and a separate user intrinsic allowlist.
The process kernel returns the Blood program's exit status through port
0xe9. The disk builder accepts trusted test programs only. ELF validation
does not make arbitrary machine code safe to run.

The user program calls SYSCALL with the number in RAX and one argument in
RDI. The result is in RAX. RCX, R11 and flags are clobbered. Call 0
returns the current identifier and call 1 exits. Unknown calls return
-38. The entry stub changes to the saved kernel stack before any push,
checks both user return addresses before SYSRET and resets user flags.
The fixture saves and restores EFER, STAR, LSTAR, FMASK, RSP0 and CR3.
Sequential user probes keep interrupts disabled. The original INT 0x80 probe is separate.

The process fixture manages two address spaces. PID bit zero selects a
slot. Higher bits hold its generation. The bootstrap CPU creates and
reaps processes, clearing the private page before reuse. One assigned
worker advances each ready process through running and exited states.
Call 0 returns the PID. Reaping consumes the exit status once. The test
exercises capacity, premature reaping, reuse and stale PID rejection.

### Paired mailboxes

Call 2 sends a byte (1–255) to the other slot in the current two-process
batch. It returns 0, -22 for invalid data, -3 for an inactive peer or -11
for a full inbox. Call 3 atomically consumes one byte or returns 0 for an
empty inbox. The kernel clears the inbox when creating a process. Reaping
and slot reuse occur only after both workers finish. No user pointers cross
this ABI.

### SMP process test

With one CPU the disk emits USRB after sequential IPC and PID reuse checks.
With 2, 4 or 8 CPUs the bootstrap CPU and one secondary claim distinct
queue entries. Each switches to its local worker stack, installs a distinct
CR3 and runs the same user ELF. The two processes exchange a request and
reply. USRIPC indicates both statuses matched, both tasks were destroyed
and both workers restored the boot address space. Additional CPUs park.
Dispatched processes are preemptible. The sequential tests run with IF clear. Kernel timer preemption is
tested independently.

From the repository root with the fork compiler and linker on PATH:

```sh
(cd freestanding/program && BLOOD_FS_USER=1 "$BLOOD_FS_COMPILER" build --offline --target freestanding-x64 -o ../../program.elf)
(cd freestanding/process && "$BLOOD_FS_COMPILER" build --offline --target freestanding-x64 -o ../../process.elf)
tools/freestanding/disk --user program.elf process.elf process.img
qemu-system-x86_64 -accel tcg -m 64M -smp 4 -display none -nodefaults -drive file=process.img,format=raw,if=ide -debugcon stdio
```

The CPU halts after the diagnostic bytes. Stop QEMU after reading them.

The process disk allocates roots independently of PID slots. Its boot
CPU checks the E820 range [0x50000, 0x80000) and maintains a free bitmap
for eight extents of six pages each. Four pages hold translation tables,
one holds the stack and one holds private data. Allocation clears the
extent and reaping releases it after the owner restores CR3. The two-PID
limit remains. The separate spaces probe still uses fixed roots.

### User preemption

On SMP, both workers enable local APIC timers. A CPL3 tick enters through
RSP0, restores kernel GS and CR3, acknowledges the controller and switches
to the local dispatcher. Resumption restores the interrupted process root
and GS before IRETQ. Call 4 reports user ticks for this execution. Both
participants require two involuntary switches before IPC and check PID
continuity. Each dispatcher checks the boot CR3 on every return. There is
one resident user context per worker and no cross-CPU migration.

The extended ABI uses RAX for the call number, RDI for the argument, RSI
for a buffer address and RDX for byte length. Call 5 returns the local
xAPIC ID, 6 writes descriptor 1 to the QEMU debug console and 7 returns
the data base. Buffer operations require a present user-writable page
and a range contained in [0x402000, 0x403000). Invalid ranges return -14.
The user fixture checks null, cross-page and oversized requests before
writing USR. Never put sensitive data on this diagnostic console.

### Buffered IPC

Calls 8 and 9 send to the paired peer and receive from the local FIFO.
Each inbox has one writer and one reader and holds four messages of
1–64 bytes. Success returns the copied length. Empty reads and full
writes return -11. A short destination returns -90 without consuming
the message. The producer publishes the tail after copying the bytes.
The single-byte mailbox remains independent.

### Initial virtual filesystem

The process kernel mounts a read-only memory node at `/rom/id` and a
shared 512-byte RAM file at `/tmp/log`. Paths are exact byte strings
without a trailing NUL. Contents survive process exit but not reboot.
The four descriptors per process (3–6) have independent offsets.
A kernel lock serializes node access. This fixture has no persistent
storage for RAM nodes.

| Call | RDI | RSI and RDX | Result |
| --- | --- | --- | --- |
| 10 open | ignored | path and length | lowest free descriptor |
| 11 read | descriptor | destination and capacity | bytes read, zero at EOF |
| 12 write | descriptor | source and size | bytes written |
| 13 close | descriptor | unused | zero |
| 14 rewind | descriptor | unused | zero |

Errors include -2 for missing paths, -9 for invalid descriptors, -14 for
bad buffers, -24 for a full descriptor table, -28 for insufficient space
and -30 for read-only writes. Oversized writes leave the file unchanged.
The program checks independent cursors, EOF, slot reuse and cross-process
visibility before reporting success.

Calls 15 (create), 16 (mkdir) and 17 (kind) take a path in RSI/RDX.
Kind returns 1 for directories and 2 for regular files. The RAM mount
allows eight dynamic nodes under /tmp with alphanumeric path components
and paths up to 63 bytes. The parent directory must already exist.
Created files have 512 bytes of capacity and start empty.

## ATA PIO

x86.ata uses bounded polling on the primary IDE slave and 28-bit LBAs.
Each request transfers 256 words. Writes issue a cache flush. The caller
owns the channel and supplies a mapped, aligned 512-byte buffer. The
storage fixture checks a test signature before overwriting sector 1.
Use disposable QEMU images only. Never attach a physical drive.

## FAT32 data disk

The volume tool creates a new sparse 64 MiB FAT32 superfloppy with
512-byte clusters, two mirrored FATs and a single root cluster. The
guest checks this layout and the fixture volume ID before use. The
persist sample rewrites the preallocated NOTE.TXT cluster, flushes
it and updates the directory size. A second boot verifies the bytes.
This driver targets these generated images only. It has no journal,
long names or FAT subdirectories.

When the BIOS disk has no embedded program, the process fixture reads
PROGRAM.ELF from the IDE slave instead. The volume builder deliberately
fragments it. Each FAT link must match both copies, stay within the
volume and terminate at exactly the required cluster count. A bad chain
returns F. The same ELF checks apply to embedded and disk programs.

## Text console

The terminal fixture assumes the QEMU PC VGA BIOS has selected 80x25
color text mode. Blood writes text cells and the hardware cursor, scrolls
the screen and polls translated PS/2 scan set 1. The keyboard supports
US letters, Shift for capitals, digits, basic punctuation, Enter and
Backspace. The keyboard test sends actual virtual key events with QMP
and reads the VGA framebuffer to check the edited text.

## Interactive Blood shell

From the repository root, use the freestanding compiler and linker setup
above. Use fresh output paths for the boot disk and the writable data disk.

```sh
export PATH="$PWD/tools/freestanding:$PATH"
(cd freestanding/shell && blood build --offline --target freestanding-x64 -o ../../shell.elf)
(cd freestanding/hello && BLOOD_FS_USER=1 blood build --offline --target freestanding-x64 -o ../../hello.elf)
disk shell.elf shell.img
volume shell-data.img --program hello.elf
qemu-system-x86_64 -m 64M -boot c -nic none \
  -drive file=shell.img,format=raw,if=ide,index=0 \
  -drive file=shell-data.img,format=raw,if=ide,index=1
```

Type `help` for commands. Input is limited to 64 characters including the
command. Use `echo TEXT` or `clear` to try the console. Use `ls` to list
the short root entries, `cat` to read NOTE.TXT and `write TEXT`
to replace it with one line. Reuse the data image to keep edits across
boots. Use `run` to execute PROGRAM.ELF synchronously in Ring 3. The hello
fixture returns 42. Only run trusted fixtures since the shell waits for
the program to exit. Use `halt` to stop the CPU and close QEMU manually.

### Persistent VFS mount

The foreground shell publishes FAT32 text files as /disk/NAME.TXT during
Ring 3 execution. The existing open, read, write, close, rewind and kind
calls share a bounded cache with four descriptors per process. The kernel
writes dirty files back on process exit. Directory changes belong to the
shell. The hello fixture demonstrates this by replacing the first byte of
NOTE.TXT with H. Use disposable images. Writes are not journaled.

The supported root has 16 short entries. Text files occupy one 512-byte
sector, with uppercase alphanumeric base names of one to eight characters.
Cluster allocation checks both FATs, preserves reserved bits and updates
both FSInfo copies. NOTE.TXT is reserved for the boot test.

### Shell arguments

The initial directory is /disk. Use `cd ..`, `cd disk`, `cd rom`,
`cd /disk`, `cd /rom`, `cd /`, `pwd` and `ls` to navigate the shell
namespace. Try `cat id` under /rom. Use Up and Down to recall commands
or `history` to print the last eight entries including the current command.

In /disk, omit the extension and separate arguments with one space.
`put log two words` creates or replaces LOG.TXT, `cat log` displays it,
`mv log old` renames it and `rm old` deletes it. `write TEXT` and `cat`
still default to NOTE.TXT. Use `run answer` to launch ANSWER.ELF.
Pass additional executables to the volume tool with repeated
`--elf NAME=path.elf` arguments. The shell test installs both samples.

### Foreground process manager

Without an embedded program the BIOS loader can stage a kernel of up to
49152 bytes. The shell uses the remaining low memory for a VFS cache
(0x30000 through 0x33fff) and two user RX snapshots at 0x35000 and
0x36000. A pending process owns its page tables, stack, writable data and
code snapshot. A later ELF load cannot change its entry page.

From /disk, use `exec answer` for immediate execution or `spawn answer`
to leave a process ready. `ps` lists the two available slots when occupied.
Use `fg PID` to run a ready process or `kill PID` to discard it and return
its frames. The PID includes a generation, so a stale command cannot
cancel a replacement process. Process execution is synchronous. The shell
cannot interrupt a running program. Only run trusted programs that exit.
