# Experimental ABI

_start disables maskable interrupts, clears DF and aligns RSP to a
16-byte boundary before call. The stack reserves 16 KiB. blood_entry uses the
SysV ABI and invokes the internal function with fastcc. AL carries the u8 return.
The IR explicitly receives noredzone. Clang is asked to use general-purpose
registers only. Parameters and composite types are not supported.
