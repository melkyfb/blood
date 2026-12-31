# Blood Freestanding · Sprint 0

Origem anomalyco/blood, branch dev, commit 418ee6e632aeb8317a7f6f9a9bea5c19c674546c.
Fork melkyfb/blood. A branch develop parte da mesma revisão.
Licença MIT, Copyright (c) 2026 Anomaly. Preservar LICENSE, THIRD-PARTY-NOTICES.md e UNICODE-LICENSE.txt.

Ambiente local Pop!_OS 26.04 x86-64, Blood 0.0.28 (#de7e0ab5),
LLVM via Clang 21.1.8, GNU binutils, Git, Bash, awk e sed.
O compilador instalado produz o IR do protótipo. Ver [resultados](audit/baseline-test-results.md).

## Reproduzir na raiz do fork

```sh
export BLOOD_CC="$HOME/.local/blood/blood-clang"  # ou clang no PATH
tools/freestanding/build
readelf -h -lW kernel.elf
objdump -d kernel.elf
tools/freestanding/test
sh tools/freestanding/audit.sh 418ee6e632aeb8317a7f6f9a9bea5c19c674546c > /tmp/blood-deps.txt
```

O build aceita, em ordem, fonte Blood, saída ELF e script GNU ld.
Gera também o objeto da função Blood com sufixo .o. O exemplo retorna 66
para a rotina de entrada, que escreve B na porta de depuração 0xe9 e para.
Requer um carregador que prepare long mode, privilégio zero e mapeie
os dois segmentos PT_LOAD nos endereços indicados, zerando a BSS.
Não executar como processo Linux. Ainda não há protocolo de boot nem teste de VM.

## ADR 001 · proposta experimental

Usar temporariamente a saída de blood build --emit ir para validar o
contrato ELF antes de alterar TargetSpec. A entrada aceita um arquivo
namespace kernel com pub fn main() -> u8 sem chamadas ou acesso à memória.
O protótipo depende do formato textual e da convenção de nomes da versão
instalada. A análise por awk é limitada e não constitui uma barreira de segurança.
Usar somente fontes confiáveis. A etapa seguinte deve emitir a função diretamente
no backend com perfil próprio, sem extrair IR de um perfil Linux.
