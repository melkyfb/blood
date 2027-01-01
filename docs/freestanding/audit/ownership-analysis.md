# Ownership

Keep blood check before emitting IR. compiler/own includes tests for
borrows, arenas and atomic addresses. The example uses only u8.
There is no evidence of guarantees for physical addresses, MMIO aliasing
or concurrency with interrupts. Those cases need dedicated tests.
