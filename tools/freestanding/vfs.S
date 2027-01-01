# VFS fixture. Nodes supply a path, backing address, length and capacity.
# A zero capacity selects a read-only node. RAM starts at 0x25000.
.section .rodata
rom_path: .ascii "/rom/id"
tmp_path: .ascii "/tmp/log"
rom_bytes: .ascii "Blood\n"
.section .data
.balign 8
nodes:
    .quad rom_path, 7, rom_bytes, 6, 0
    .quad tmp_path, 8, 0x25000, 0, 512
    .quad tmp_path, 4, 0, 0, -1
    .quad rom_path, 4, 0, 0, -1
dynamic_nodes:
    .zero 8 * 40
nodes_end:
.balign 8
vfs_lock: .quad 0

.section .text
vfs_call:
    cmp $13, %rax
    jb 2f
    cmp $14, %rax
    jbe 1f
2:  call check_buffer
    jc bad_buffer
1:  push %r8
    push %r9
    push %r10
    push %rdi
    push %rsi
    push %rdx
    push %rcx
    mov %gs:56, %r8
    and $1, %r8d
    shl $6, %r8
    add $0x25200, %r8
    # Serialize offsets and shared file contents. Never wait for user input.
1:  mov $1, %r11d
    xchg %r11, vfs_lock(%rip)
    test %r11, %r11
    jz 2f
    pause
    jmp 1b
2:  cmp $15, %rax
    jae vfs_open
    cmp $10, %rax
    je vfs_open
    sub $3, %rdi
    cmp $3, %rdi
    ja vfs_bad_fd
    shl $4, %rdi
    add %rdi, %r8
    mov (%r8), %r9
    test %r9, %r9
    jz vfs_bad_fd
    cmp $13, %rax
    je vfs_close
    cmp $14, %rax
    je vfs_rewind
    mov 8(%r8), %r10
    cmp $12, %rax
    je vfs_write
    # Read at most the remaining file length.
    mov 24(%r9), %rax
    sub %r10, %rax
    cmp %rdx, %rax
    cmova %rdx, %rax
    mov %rsi, %rdi
    mov 16(%r9), %rsi
    add %r10, %rsi
    mov %rax, %rcx
    rep movsb
    add %rax, 8(%r8)
    jmp vfs_done
vfs_write:
    mov 32(%r9), %rax
    test %rax, %rax
    jz vfs_readonly
    sub %r10, %rax
    cmp %rdx, %rax
    jb vfs_full
    mov 16(%r9), %rdi
    add %r10, %rdi
    mov %rdx, %rcx
    rep movsb
    add %rdx, %r10
    mov %r10, 8(%r8)
    cmp 24(%r9), %r10
    jbe 1f
    mov %r10, 24(%r9)
1:  cmp $0x30000, %r9
    jb 2f
    cmp $0x30280, %r9
    jae 2f
    test %rdx, %rdx
    jz 2f
    mov (%r9), %rdi
    movb $1, 20(%rdi)
2:  mov %rdx, %rax
    jmp vfs_done
vfs_open:
    test %rdx, %rdx
    jz vfs_missing
    lea nodes(%rip), %r9
    lea nodes_end(%rip), %r10
    mov %rsi, %r11
1:  cmp 8(%r9), %rdx
    jne 2f
    mov %r11, %rsi
    mov (%r9), %rdi
    mov %rdx, %rcx
    repe cmpsb
    je 3f
2:  add $40, %r9
    cmp %r10, %r9
    jb 1b
    cmp $0x30280, %r10
    je 6f
    cmpq $1, 0x2fc00
    jne 6f
    mov $0x30000, %r9
    mov $0x30280, %r10
    jmp 1b
6:  lea nodes_end(%rip), %r10
    cmp $15, %rax
    je vfs_create
    cmp $16, %rax
    je vfs_create
vfs_missing:
    mov $-2, %rax
    jmp vfs_done
3:  cmp $17, %rax
    je vfs_kind
    cmp $10, %rax
    jne vfs_exists
    cmpq $-1, 32(%r9)
    je vfs_directory
    mov $3, %eax
4:  cmpq $0, (%r8)
    je 5f
    add $16, %r8
    inc %eax
    cmp $7, %eax
    jb 4b
    mov $-24, %rax
    jmp vfs_done
5:  mov %r9, (%r8)
    movq $0, 8(%r8)
    jmp vfs_done
vfs_close:
    movq $0, (%r8)
vfs_rewind:
    movq $0, 8(%r8)
    xor %eax, %eax
    jmp vfs_done
vfs_bad_fd:
    mov $-9, %rax
    jmp vfs_done
vfs_readonly:
    mov $-30, %rax
    jmp vfs_done
vfs_full:
    mov $-28, %rax
vfs_done:
    movq $0, vfs_lock(%rip)
    pop %rcx
    pop %rdx
    pop %rsi
    pop %rdi
    pop %r10
    pop %r9
    pop %r8
    jmp process_return

vfs_kind:
    mov $2, %eax
    cmpq $-1, 32(%r9)
    jne vfs_done
    dec %eax
    jmp vfs_done
vfs_exists:
    mov $-17, %rax
    jmp vfs_done
vfs_directory:
    mov $-21, %rax
    jmp vfs_done

# Only exact /tmp paths with nonempty alphanumeric components are mutable.
# Directory records use capacity -1 and cannot become file descriptors.
vfs_create:
    cmp $6, %rdx
    jb vfs_invalid
    cmp $63, %rdx
    ja vfs_invalid
    cmpl $0x706d742f, (%r11)
    jne vfs_readonly
    cmpb $47, 4(%r11)
    jne vfs_invalid
    mov $4, %r8d
    mov $5, %ecx
1:  movzbl (%r11,%rcx), %edi
    cmp $47, %edi
    jne 2f
    lea 1(%r8), %rsi
    cmp %rsi, %rcx
    je vfs_invalid
    mov %rcx, %r8
    jmp 3f
2:  sub $48, %edi
    cmp $9, %edi
    jbe 3f
    add $48, %edi
    or $32, %edi
    sub $97, %edi
    cmp $25, %edi
    ja vfs_invalid
3:  inc %rcx
    cmp %rdx, %rcx
    jb 1b
    dec %rcx
    cmp %rcx, %r8
    je vfs_invalid
    lea nodes(%rip), %r9
4:  cmpq $-1, 32(%r9)
    jne 5f
    cmp %r8, 8(%r9)
    jne 5f
    mov %r8, %rcx
    mov %r11, %rsi
    mov (%r9), %rdi
    repe cmpsb
    je 6f
5:  add $40, %r9
    cmp %r10, %r9
    jb 4b
    jmp vfs_missing
6:  lea dynamic_nodes(%rip), %r9
    mov $0x26000, %edi
7:  cmpq $0, 8(%r9)
    je 8f
    add $576, %rdi
    add $40, %r9
    cmp %r10, %r9
    jb 7b
    jmp vfs_full
8:  mov %rdi, (%r9)
    mov %rdx, 8(%r9)
    lea 64(%rdi), %r8
    mov %r8, 16(%r9)
    movq $512, 32(%r9)
    cmp $16, %rax
    jne 9f
    movq $-1, 32(%r9)
9:  mov %rdx, %rcx
    mov %r11, %rsi
    rep movsb
    xor %eax, %eax
    jmp vfs_done
vfs_invalid:
    mov $-22, %rax
    jmp vfs_done
