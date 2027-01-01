OUTPUT_FORMAT(elf64-x86-64)
ENTRY(_start)
PHDRS {
    code PT_LOAD FLAGS(5);
    data PT_LOAD FLAGS(6);
}
SECTIONS {
    . = 0x200000;
    .text : { KEEP(*(.text.boot)) *(.text .text.*) } :code
    .rodata : { *(.rodata .rodata.*) } :code
    . = ALIGN(4096);
    .data : { *(.data .data.*) } :data
    .bss (NOLOAD) : { *(.bss .bss.*) } :data
    ASSERT(. <= 0x400000, "ELF exceeds the smoke loader mapping")
    /DISCARD/ : { *(.comment .note.GNU-stack) }
}
