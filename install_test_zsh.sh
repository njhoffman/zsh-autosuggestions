#!/bin/sh

set -ex

mkdir zsh-build
cd zsh-build

# codeload is not rate limited like api.github.com; -f fails on an HTTP
# error, rather than handing the error page to tar
# "master" builds zsh's development branch
if [ "$TEST_ZSH_VERSION" = master ]; then
	ref=refs/heads/master
else
	ref=refs/tags/zsh-$TEST_ZSH_VERSION
fi
curl -fsSL --retry 3 -o ../zsh.tar.gz "https://codeload.github.com/zsh-users/zsh/tar.gz/$ref"
tar xzf ../zsh.tar.gz --strip=1
rm -f ../zsh.tar.gz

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
