#!/bin/sh

set -ex

mkdir zsh-build
cd zsh-build

curl -L https://api.github.com/repos/zsh-users/zsh/tarball/zsh-$TEST_ZSH_VERSION | tar xz --strip=1

./Util/preconfig

# GCC 14 makes implicit declarations errors, which fails the configure
# probes of zsh before 5.9 (it then misdetects ncurses' boolcodes and the
# build stops on conflicting types); build those with the old leniency
case $TEST_ZSH_VERSION in
	5.[0-8]*) export CFLAGS="-O2 -fpermissive" ;;
esac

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
