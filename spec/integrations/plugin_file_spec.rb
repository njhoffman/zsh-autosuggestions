describe 'the plugin file' do
  it 'loads from another directory without FUNCTION_ARGZERO' do
    session.run_command("cd /; setopt NO_FUNCTION_ARGZERO; source #{Dir.pwd}/zsh-autosuggestions.plugin.zsh && print lo''aded")
    wait_for { session.content }.to end_with('loaded')
    expect(session.content).not_to include('no such file')
  end

  it "leaves the shell's $0 as it was without FUNCTION_ARGZERO" do
    session.run_command("setopt NO_FUNCTION_ARGZERO; before=$0; source #{Dir.pwd}/zsh-autosuggestions.plugin.zsh; " \
                        '[[ $0 == $before ]] && print s""ame')
    wait_for { session.content }.to end_with('same')
  end

  it 'loads in full from its own directory' do
    session.run_command("source #{Dir.pwd}/zsh-autosuggestions.plugin.zsh && print -r -- ${+functions[_zsh_autosuggest_start]}")
    wait_for { session.content }.to end_with('1')
  end
end
