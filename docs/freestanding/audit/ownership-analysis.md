# Ownership

Manter blood check antes de emitir IR. compiler/own inclui testes de
empréstimos, arenas e endereços atômicos. O exemplo usa apenas u8.
Não há evidência de garantias para endereços físicos, aliasing de MMIO
ou concorrência com interrupções. Esses casos precisam de testes próprios.
