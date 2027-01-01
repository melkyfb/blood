OUTPUT_FORMAT(elf64-x86-64)
ENTRY(_start)
PHDRS { code PT_LOAD FLAGS(5); }
SECTIONS {
    . = 0x400000;
    .text : { *(.text.entry) *(.text .text.*) *(.rodata .rodata.*) } :code
    ASSERT(. <= 0x401000, "User code exceeds one page")
    /DISCARD/ : { *(.comment .note.GNU-stack .eh_frame) }
}
