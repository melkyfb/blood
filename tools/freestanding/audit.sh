#!/bin/sh
set -eu
for pattern in 'malloc|calloc|realloc|free' 'memcpy|memmove|memset|memcmp' 'pthread|libc|glibc|syscall' 'target_triple|target_profile|data_layout' 'panic|abort|unwind|exception' 'unsafe|ownership|borrow|lifetime' 'atomic|volatile|fence' 'linker|crt0|crt1|dynamic_link'; do
    git grep -nE "$pattern" "${1:-HEAD}" -- compiler std || test $? = 1
done
