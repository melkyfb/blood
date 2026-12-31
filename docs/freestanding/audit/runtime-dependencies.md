# Runtime

compiler/llvm/runtime/libc.blood chama malloc. O alocador de
runtime/freestanding.blood tem testes para wasm32 e usa memória linear.
O exemplo exclui ambos e dispensa heap. Chamadas de trap ou auxiliares
de memória exigirão implementações próprias antes de ampliar o suporte.
