describe 'the plugin file' do
  it 'loads from another directory without FUNCTION_ARGZERO' do
    session.run_command("cd /; setopt NO_FUNCTION_ARGZERO; source #{Dir.pwd}/zsh-autosuggestions.plugin.zsh && print loaded")
    wait_for { session.content }.to end_with('loaded')
    expect(session.content).not_to include('no such file')
  end
end
