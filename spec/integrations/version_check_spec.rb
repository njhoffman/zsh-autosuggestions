require 'open3'

describe 'sourcing the plugin in a zsh older than 5.8' do
  it 'refuses with a message and defines nothing' do
    script = 'ZSH_VERSION=5.7.1; source ./zsh-autosuggestions.zsh; print -r -- "rc=$? loaded=${+functions[_zsh_autosuggest_start]}"'
    out, err, = Open3.capture3({ 'HISTFILE' => '' }, TerminalSession::ZSH_BIN, '-f', '-c', script)
    expect(err).to eq("zsh-autosuggestions: zsh 5.8 or later is required (found 5.7.1)\n")
    expect(out).to eq("rc=1 loaded=0\n")
  end
end
