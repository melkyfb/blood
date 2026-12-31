# Initial inventory

compiler/syntax handles lexical and syntactic analysis. compiler/check and
compiler/own validate programs before compiler/bir and compiler/llvm.
compiler/drive coordinates the build, compiler/emit invokes external tools,
and compiler/runner organizes tests. The compiler is self-hosted and requires
a seed Blood compiler. The automated inventory found 46,800 output lines
in compiler and std, including tests, comments and repeated matches.
The classification below is preliminary.
