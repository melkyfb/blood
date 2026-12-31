# Perfis

compiler/codegen/target_profile.blood centraliza TargetSpec e TargetProfile.
compiler/drive_core/target.blood consome os perfis. Falta um destino
x86_64-unknown-none-elf. O protótipo fornece esse triple ao Clang e remove
atributos de CPU herdados ao construir a nova função LLVM.
