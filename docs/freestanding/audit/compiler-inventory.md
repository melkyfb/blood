# Inventário inicial

compiler/syntax concentra análise léxica e sintática. compiler/check e
compiler/own validam os programas antes de compiler/bir e compiler/llvm.
compiler/drive coordena o build, compiler/emit invoca ferramentas externas
e compiler/runner organiza testes. O compilador é self-hosted e requer
um Blood inicial. O inventário automatizado encontrou 46.800 linhas de
saída em compiler e std, incluindo testes, comentários e correspondências
repetidas. A classificação abaixo é preliminar.
