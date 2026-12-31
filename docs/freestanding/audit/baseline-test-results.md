# Resultados locais da baseline

Blood 0.0.28 compilou o upstream sem modificações com
`blood build --dev blood.drive.main -o .git/blood-new`.
O executável reportou Blood 0.0.29, store vintage 0a10e4f8.

- `blood test compiler/codegen/target_profile_tests.blood` passou 3 de 3.
- `blood test compiler/drive_core/target_tests.blood compiler/drive/build/targets_tests.blood`
  passou 39 de 39. A primeira execução falhou em um teste de WebAssembly
  por falta de wasm-ld no PATH. A repetição usou LLD 23.1.8 do Rust estável
  em lib/rustlib/x86_64-unknown-linux-gnu/bin/gcc-ld.
- `tools/freestanding/test` passou com 0.0.28. Verificou objeto relocável,
  ELF64 x86-64 estático, entrada, segmentos, símbolos, valores 66 e 67
  na desmontagem e recusa de uma dependência de ambiente.

A suíte completa e o workflow remoto ainda não foram validados.

O mesmo teste passou com o compilador recompilado 0.0.29 após gerar
a biblioteca padrão correspondente (393 arquivos). Sem ela o teste
negativo falhava prematuramente na resolução de std.sys.Env.

```sh
.git/blood-new build --std-store .git/std-store
mkdir -p .git/bin
ln -sf ../blood-new .git/bin/blood
PATH="$PWD/.git/bin:$PATH" BLOOD_STD_STORE="$PWD/.git/std-store" tools/freestanding/test
```

O teste tools/freestanding/boot-test passou no QEMU 10.2.1 com TCG,
SeaBIOS e Blood 0.0.28. As duas imagens produziram respectivamente B
e C na porta 0xe9 após a mudança do retorno de 66 para 67.
