# Perfis

compiler/codegen/target_profile.blood centraliza TargetSpec e TargetProfile.
compiler/drive_core/target.blood consome os perfis. Falta um destino
x86_64-unknown-none-elf. O protótipo fornece esse triple ao llc e ao Clang
para o assembly. BLOOD_CPU=generic evita herdar o modelo da CPU local.
O IR inicial ainda usa o layout do Linux x86-64.

A branch experimental upstream/simon/os-pr03-target-none (763d947fd)
introduz none-x64, mas documenta dependências de C e TLS e preserva a
red zone. A integração dessa revisão exige resolver conflitos em TargetSpec,
emissão e driver. Ela não foi incorporada.
