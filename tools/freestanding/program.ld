OUTPUT_FORMAT(elf64-x86-64)
ENTRY(_start)
PHDRS { code PT_LOAD FLAGS(5); data PT_LOAD FLAGS(6); }
SECTIONS {
    . = 0x400000;
    .text : { *(.text.entry) *(.text .text.*) *(.rodata .rodata.*) } :code
    ASSERT(. <= 0x401000, "User code exceeds one page")
    .data 0x402000 : { QUAD(0x424c4f4f44) *(.data .data.*) } :data
    .bss (NOLOAD) : { user_bss = .; . += 16; *(.bss .bss.*) } :data
    ASSERT(. <= 0x403000, "User data exceeds one page")
    /DISCARD/ : { *(.comment .note.GNU-stack .eh_frame) }
}
