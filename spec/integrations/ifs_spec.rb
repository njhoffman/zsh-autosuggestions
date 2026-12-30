describe 'with IFS set to a newline' do
  let(:before_sourcing) do
    -> { session.run_command('autoload -Uz compinit && compinit -u -D') }
  end

  let(:options) { ['printf -v IFS "\n"'] }

  it 'still completes through the wrapped completion widgets' do
    session.send_string('ls zsh-autosuggestions.plu').send_keys('tab')
    wait_for { session.content }.to eq('ls zsh-autosuggestions.plugin.zsh')
  end
end
