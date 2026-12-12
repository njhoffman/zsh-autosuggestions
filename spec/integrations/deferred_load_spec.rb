# Loaders such as zsh-defer source plugins from inside zle, after the first
# prompt; suggestions should work on that same command line (#481)
describe 'sourcing the plugin while zle is active' do
  let(:late) { TerminalSession.new }

  after { late.destroy }

  it 'binds the widgets at once' do
    late.run_command('print -s "echo hello"')
    late.run_command('load-it() { source zsh-autosuggestions.zsh }; zle -N load-it; bindkey ^T load-it')
    late.clear_screen
    late.send_keys('C-t')
    late.send_string('ec')
    wait_for { late.content }.to eq('echo hello')
  end
end
