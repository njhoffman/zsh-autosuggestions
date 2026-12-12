FROM ruby:3.3-alpine

ARG TEST_ZSH_VERSION
RUN : "${TEST_ZSH_VERSION:?}"

RUN apk add --no-cache autoconf
RUN apk add --no-cache libtool
RUN apk add --no-cache libcap-dev
RUN apk add --no-cache pcre-dev
# zsh after 5.9 (master) links PCRE2
RUN apk add --no-cache pcre2-dev
RUN apk add --no-cache curl
RUN apk add --no-cache build-base
RUN apk add --no-cache ncurses-dev
RUN apk add --no-cache tmux

WORKDIR /zsh-autosuggestions

ADD install_test_zsh.sh ./
RUN ./install_test_zsh.sh

ENV BUNDLE_PATH=/usr/local/bundle

ADD Gemfile Gemfile.lock ./
RUN bundle install

# The histdb strategy specs, and fetching the syntax highlighters (make deps)
RUN apk add --no-cache sqlite git
