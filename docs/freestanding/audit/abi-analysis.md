# ABI experimental

_start desativa interrupções mascaráveis, limpa DF e alinha RSP em 16
bytes antes de call. A pilha reserva 16 KiB. blood_entry usa ABI SysV
e invoca a função interna com fastcc. AL transporta o retorno u8.
O IR recebe noredzone explicitamente. Apenas registradores gerais são
solicitados ao Clang. Não há suporte a parâmetros ou tipos compostos.
