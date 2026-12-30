require 'open3'
require 'tmpdir'

# WARN_NESTED_VAR and WARN_CREATE_GLOBAL: the plugin's functions that run with
# the user's options (fetch, the strategies, the async helpers, the recorder's
# hooks) must not set a parameter of an enclosing scope by plain assignment
describe 'with WARN_NESTED_VAR and WARN_CREATE_GLOBAL set' do
  it 'prints no warnings from the fetch, the async helpers or the recorder' do
    Dir.mktmpdir('zas-warn-') do |dir|
      script = <<~ZSH
        fc -p /dev/null 100 0
        print -s 'echo hello world'; print -s 'ls | grep foo'
        ZSH_AUTOSUGGEST_RECORDER_FILE=#{dir}/rec
        ZSH_AUTOSUGGEST_STRATEGY=(directory pipe match_prev_cmd history)
        ZSH_AUTOSUGGEST_EXISTING_COMMANDS=1 ZSH_AUTOSUGGEST_SKIP_FAILED=1
        source ./zsh-autosuggestions.zsh
        setopt warn_nested_var warn_create_global
        for f in ${(k)functions[(I)_zsh_autosuggest_*(precmd|preexec)*]}; do $f 'echo hi' 'echo hi' 'echo hi'; done
        f() { local suggestion suggestion_strategy; _zsh_autosuggest_fetch_suggestion "$1"; print -r -- "$suggestion"; }
        f ec; f 'ls | g'; f zz
        exec {fd}< <(print 123)
        _ZSH_AUTOSUGGEST_ASYNC_FD=$fd
        _zsh_autosuggest_async_read_pid
        _zsh_autosuggest_async_cancel
      ZSH
      out, err, = Open3.capture3({ 'HISTFILE' => '' }, TerminalSession::ZSH_BIN, '-f', '-c', script)
      expect(err).to eq('')
      expect(out).to eq("echo hello world\nls | grep foo\n\n")
    end
  end
end
