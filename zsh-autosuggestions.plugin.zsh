# This file's path, without assigning $0 (under NO_FUNCTION_ARGZERO that is
# the shell's own): $ZERO from a plugin manager that evaluates the file, else
# $0, else the file being read
() { source ${1:A:h}/zsh-autosuggestions.zsh } ${ZERO:-${${0:#$ZSH_ARGZERO}:-${(%):-%N}}}
