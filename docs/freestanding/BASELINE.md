# Blood Freestanding · Sprint 0

Origem anomalyco/blood, branch dev, commit 418ee6e632aeb8317a7f6f9a9bea5c19c674546c.
Fork melkyfb/blood. A branch develop parte da mesma revisão.
Licença MIT, Copyright (c) 2026 Anomaly. Preservar LICENSE, THIRD-PARTY-NOTICES.md e UNICODE-LICENSE.txt.

Ambiente local Pop!_OS 26.04 x86-64, Blood 0.0.28 (#de7e0ab5),
LLVM 21.1.8 (llvm-link, llvm-dis, opt, llc e Clang), GNU binutils, Git, Bash, awk e sed.
O compilador instalado produz o IR do protótipo. Ver [resultados](audit/baseline-test-results.md).

## Reproduzir na raiz do fork

```sh
export PATH="/usr/lib/llvm-21/bin:$PATH"  # ajuste à instalação local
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
com `namespace kernel` e `pub fn main() -> u8`. Funções auxiliares
inteiras e desvios simples são aceitos. Veja `examples/bare-metal/functions.blood`,
que calcula D com duas funções privadas. As chamadas podem ser eliminadas por O2.

O driver junta os módulos da aplicação com llvm-link, adiciona uma ponte
SysV para fastcc, internaliza símbolos e elimina definições inalcançáveis.
Após promover variáveis locais a registradores, verifica dependências
antes de O2. Aplica noredzone a todas as funções e pede ao llc um objeto
x86_64-unknown-none-elf estático sem SSE, MMX ou x87.

A identificação da entrada e a checagem conservadora de instruções ainda
dependem do formato textual do LLVM e da convenção de nomes do Blood.
Use somente fontes confiáveis. Operações com traps, ponteiros e serviços
hospedados podem ser recusadas. O frontend ainda usa o perfil Linux x86-64.
A etapa seguinte é integrar um perfil próprio ao compilador.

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

## Disco BIOS experimental

O segundo caminho de boot usa apenas um disco IDE virtual e SeaBIOS.
Requer Python 3, GNU as e ld. A saída precisa ser um arquivo novo.

```sh
tools/freestanding/build
tools/freestanding/disk kernel.elf kernel.img
qemu-system-x86_64 -accel tcg -m 64M -nodefaults -display none -nic none \
    -boot c -drive file=kernel.img,format=raw,if=ide -debugcon stdio
```

O console exibe B e o convidado permanece em HLT. Use Ctrl+C para sair.
O primeiro setor lê 64 setores por INT 13h, ativa A20 e entra em modo
protegido. Copia os dois segmentos para p_paddr, zera o restante até
p_memsz, configura paginação e entra em long mode. O salto usa e_entry.
O teste automatizado também cobre um ELF ligado em 0x280000.

Use apenas imagens geradas localmente e mantidas intactas. A validação
acontece na montagem do disco e o setor de boot confia nos bytes lidos.
O formato aceita até 32 KiB de ELF e dois segmentos PT_LOAD ordenados
RX e RW entre 2 e 4 MiB com endereços físicos e virtuais iguais. A paginação
inicial é RWX. A imagem é para testes em VM, sem suporte UEFI ou Limine.

## ELF direto pelo compilador do fork

Na raiz do repositório, com as dependências da seção de reprodução,
compile o fork e exponha o driver de link no PATH.

```sh
blood build --dev blood.drive.main -o "$PWD/.git/blood-fs"
export BLOOD_FS_COMPILER="$PWD/.git/blood-fs"
export PATH="$PWD/tools/freestanding:$PATH"
export BLOOD_STD_STORE=0
```

Em um pacote independente que define uma entrada infalível `main() -> u8`,
use um destes comandos.

```sh
"$BLOOD_FS_COMPILER" build --target freestanding-x64 -o kernel.elf
"$BLOOD_FS_COMPILER" build --target x86_64-unknown-none-elf --json -o kernel.elf
BLOOD_FS_LD_SCRIPT=custom.ld "$BLOOD_FS_COMPILER" build --target freestanding-x64 -o custom.elf
```

O compilador usa uma pasta temporária para o IR e chama blood-freestanding-ld
pelo PATH com argumentos separados. Mantenha start.S e kernel.ld ao lado
do driver. Ele depende de Bash, LLVM, Clang, GNU binutils e coreutils no host.
A saída é publicada apenas após o link, por renomeação no mesmo sistema de
arquivos. O ELF é uma imagem para carregamento em bare metal. Não o execute
como processo Linux. O modo direto gera somente o ELF. Para obter também
o objeto, use tools/freestanding/build. A rota direta é de release e não
aceita --dev, bibliotecas, sanitizadores ou opções personalizadas de otimização.

## Exportação experimental pelo compilador do fork

A partir da raiz do fork, com as ferramentas LLVM no PATH e BLOOD_CC
configurado, gere o compilador e valide os exemplos sem biblioteca padrão.

```sh
blood build --dev blood.drive.main -o "$PWD/.git/blood-fs"
export BLOOD_FS_COMPILER="$PWD/.git/blood-fs"
export BLOOD_STD_STORE=0
tools/freestanding/compiler-test
tools/freestanding/build examples/bare-metal/functions.blood functions.elf
tools/freestanding/boot-test
```

Em um pacote Blood com entrada infalível e retorno u8, o comando
`"$BLOOD_FS_COMPILER" build --target freestanding-x64 --emit ir -o ir`
aceita também o nome x86_64-unknown-none-elf. Use uma pasta nova.
O compilador resolve o símbolo da entrada pela ABI e exporta a ponte
blood_entry junto aos módulos da aplicação. O manifesto tem a versão
blood.freestanding.ir.v1. O driver consome esses módulos diretamente.
Sem BLOOD_FS_COMPILER, ele usa a rota compatível com a versão publicada.

O perfil de consulta para tipos e seleção condicional continua sendo Linux
SysV x86-64. Os módulos exportados usam o triple bare metal e noredzone.
Não use condicionais de SO, FFI, chamadas ao host ou módulos que exijam
o runtime. A verificação de dependências e a ligação final ainda pertencem
ao driver blood-freestanding-ld. O modo de exportação não executa esses passos.

## Sincronização com anomalyco/blood

A primeira atualização incorpora dev até b9ec6af1e4807c8de00e032aa578545a73744a26.
O hook local em .git/hooks/pre-commit corresponde a tools/freestanding/hooks/pre-commit.
Ele precisa de rede, busca upstream/dev e confere se HEAD ou um dos pais
da integração contém essa revisão. Quando dev avança, integrar em uma branch
de sincronização com `git merge --no-ff --no-commit upstream/dev`, validar
e concluir com `git commit`. O hook não altera o índice. Um clone novo
não instala hooks automaticamente.
