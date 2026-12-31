# QEMU Multiboot v1 test trampoline. The generic loader loads the ELF64 separately.
.code32
.section .text
.balign 4
.long 0x1badb002, 0, -0x1badb002
.global _start
_start:
    cli
    cld
    mov $tables, %edi
    xor %eax, %eax
    mov $3072, %ecx
    rep stosl
    movl $(tables+4096+3), tables
    movl $(tables+8192+3), tables+4096
    # Two 2 MiB identity mappings cover the trampoline and the sample.
    movl $0x83, tables+8192
    movl $0x200083, tables+8200
    lgdt descriptor
    mov %cr4, %eax
    or $0x20, %eax
    mov %eax, %cr4
    mov $tables, %eax
    mov %eax, %cr3
    mov $0xc0000080, %ecx
    rdmsr
    or $0x100, %eax
    wrmsr
    mov %cr0, %eax
    or $0x80000000, %eax
    mov %eax, %cr0
    ljmp $8, $0x200000
.balign 8
gdt:
    .quad 0
    .quad 0x00af9a000000ffff
descriptor:
    .word descriptor-gdt-1
    .long gdt
.bss
.balign 4096
tables:
    .skip 12288
