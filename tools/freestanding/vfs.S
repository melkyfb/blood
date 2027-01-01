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
nodes_end:
.balign 8
vfs_lock: .quad 0

.section .text
vfs_call:
    cmp $13, %rax
    jae 1f
    call check_buffer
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
2:  cmp $10, %rax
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
1:  mov %rdx, %rax
    jmp vfs_done
vfs_open:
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
    mov $-2, %rax
    jmp vfs_done
3:  mov $3, %eax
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
