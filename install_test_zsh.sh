#!/bin/sh

set -ex

mkdir zsh-build
cd zsh-build

curl -L https://api.github.com/repos/zsh-users/zsh/tarball/zsh-$TEST_ZSH_VERSION | tar xz --strip=1

./Util/preconfig

# GCC 14 makes implicit declarations errors, which fails zsh's configure
# probes (5.9 included): it then misdetects ncurses' boolcodes and the build
# stops on conflicting types. Build with the old leniency.
export CFLAGS="-O2 -fpermissive"

./configure --enable-pcre \
            --enable-cap \
            --enable-multibyte \
            --with-term-lib='ncursesw tinfo' \
            --with-tcsetpgrp

make install.bin
make install.modules
make install.fns

cd ..

rm -rf zsh-build
