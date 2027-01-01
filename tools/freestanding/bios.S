# Test disk layout: boot sector followed by 96 sectors of trusted ELF64.
.code16
.global _start
_start:
    cli
    xor %ax, %ax
    mov %ax, %ss
    mov $0x7c00, %sp
    mov %ax, %ds
    sti
    mov $packet, %si
    mov $0x42, %ah
    int $0x13
    jc fail
    # Publish a complete map only. 64 aligned 24-byte records at 0x5008.
    xor %ebx, %ebx
    mov %bx, %es
    mov %ebx, 0x5004
    mov $0x5008, %di
e820:
    mov $0xe820, %eax
    mov $0x534d4150, %edx
    mov $24, %ecx
    movl $1, %es:20(%di)
    int $0x15
    jc map_end
    cmp $0x534d4150, %eax
    jne fail
    cmp $20, %ecx
    jb fail
    incl 0x5004
    add $24, %di
    test %ebx, %ebx
    jz map_end
    cmp $0x5608, %di
    jb e820
    jmp fail
map_end:
    cmpl $0, 0x5004
    je fail
    movl $0x534d4150, 0x5000
    cli
    in $0x92, %al
    and $0xfe, %al
    or $2, %al
    out %al, $0x92
    lgdt descriptor
    mov %cr0, %eax
    or $1, %eax
    mov %eax, %cr0
    ljmp $8, $protected
fail:
    cli
    mov $'!', %al
    out %al, $0xe9
1:  hlt
    jmp 1b

.balign 8
packet:
    .byte 16, 0
    .word 96, 0, 0x1000
    .quad 1
gdt:
    .quad 0
    .quad 0x00cf9a000000ffff
    .quad 0x00cf92000000ffff
    .quad 0x00af9a000000ffff
descriptor:
    .word descriptor-gdt-1
    .long gdt

.code32
.set image, 0x10000
protected:
    mov $16, %ax
    mov %ax, %ds
    mov %ax, %es
    mov %ax, %ss
    mov $0x7c00, %esp
    cld
    # The disk builder checks all offsets and sizes before packaging.
    mov image+32, %ebx
    add $image, %ebx
    movzwl image+56, %ebp
segment:
    mov 8(%ebx), %esi
    add $image, %esi
    mov 24(%ebx), %edi
    mov 32(%ebx), %ecx
    rep movsb
    mov 40(%ebx), %ecx
    sub 32(%ebx), %ecx
    xor %eax, %eax
    rep stosb
    add $56, %ebx
    dec %ebp
    jnz segment

    # Identity map the first 4 MiB using two large pages.
    mov $0x1000, %edi
.ifdef BLOOD_EDU
    mov $4096, %ecx
.else
    mov $3072, %ecx
.endif
    rep stosl
    movl $0x2003, 0x1000
    movl $0x3003, 0x2000
    movl $0x83, 0x3000
    movl $0x200083, 0x3008
.ifdef BLOOD_EDU
    # Check the device ID and firmware memory decoding before using BAR0.
    mov $0xcf8, %dx
    mov $0x80002000, %eax
    outl %eax, %dx
    mov $0xcfc, %dx
    inl %dx, %eax
    cmp $0x11e81234, %eax
    jne no_edu
    mov $0xcf8, %dx
    mov $0x80002004, %eax
    outl %eax, %dx
    mov $0xcfc, %dx
    inw %dx, %ax
    test $2, %al
    jz no_edu
    mov $0xcf8, %dx
    mov $0x80002010, %eax
    outl %eax, %dx
    mov $0xcfc, %dx
    inl %dx, %eax
    test $0xfff, %eax
    jnz no_edu
    cmp $0x400000, %eax
    jb no_edu
    # Map one uncached page at 4 MiB (PWT + PCD with the default PAT).
    or $0x1b, %eax
    mov %eax, 0x4000
    movl $0x4003, 0x3010
    jmp paging
no_edu:
    mov $33, %al
    out %al, $0xe9
1:  hlt
    jmp 1b
paging:
.endif
    mov %cr4, %eax
    or $0x20, %eax
    mov %eax, %cr4
    mov $0x1000, %eax
    mov %eax, %cr3
    mov $0xc0000080, %ecx
    rdmsr
    or $0x100, %eax
    wrmsr
    mov %cr0, %eax
    or $0x80000000, %eax
    mov %eax, %cr0
    ljmp $24, $long_mode
.code64
long_mode:
.ifdef BLOOD_LARGE
    # Standalone kernels may fill the entire 96-sector staging area.
    # After copying both segments, clear the embedded user length.
    movq $0, 0x18ff8
.endif
    mov image+24, %eax
    jmp *%rax
.org 510
.word 0xaa55
