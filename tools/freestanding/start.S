.section .text.boot,"ax"
.global _start
_start:
    cli
    cld
    lea stack_top(%rip), %rsp
    call blood_entry
    outb %al, $0xe9
1:  hlt
    jmp 1b

.section .bss.stack,"aw",@nobits
.balign 16
.skip 16384
stack_top:
.section .note.GNU-stack,"",@progbits
