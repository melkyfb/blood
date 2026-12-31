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
Não executar como processo Linux. O teste abaixo usa o carregador do QEMU.

## ADR 001 · proposta experimental

Usar temporariamente a saída de blood build --emit ir para validar o
contrato ELF antes de alterar TargetSpec. A entrada aceita um arquivo
namespace kernel com pub fn main() -> u8 sem chamadas ou acesso à memória.
O protótipo depende do formato textual e da convenção de nomes da versão
instalada. A análise por awk é limitada e não constitui uma barreira de segurança.
Usar somente fontes confiáveis. A etapa seguinte deve emitir a função diretamente
no backend com perfil próprio, sem extrair IR de um perfil Linux.

## Teste de execução x86-64

Com qemu-system-x86_64, SeaBIOS, GNU binutils e coreutils instalados,
execute `tools/freestanding/boot-test` na raiz com BLOOD_CC configurado
como no build. Para uma instalação extraída fora do sistema, QEMU_DATA
aponta para share/qemu e QEMU_BIOS para o arquivo bios-256k.bin.

O QEMU carrega os segmentos do ELF64 com o dispositivo loader.
O firmware inicia um ELF32 Multiboot de teste em 1 MiB. Ele monta
tabelas de páginas para os primeiros 4 MiB, ativa long mode e salta para
0x200000. Este endereço é fixo e vale para o script padrão. O mapeamento
temporário permite escrita e execução, sem proteção de páginas por segmento.
Esse ensaio não valida Limine, UEFI nem boot autônomo em hardware.

Cada execução deve escrever exatamente um byte na porta 0xe9. O teste
interrompe a VM após quatro segundos porque o programa termina em HLT.
Uma saída antecipada ou um byte incorreto reprova o teste.
