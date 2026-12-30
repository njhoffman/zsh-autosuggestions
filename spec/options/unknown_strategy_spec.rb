describe 'an unknown name in ZSH_AUTOSUGGEST_STRATEGY' do
  shared_examples 'skipping it' do
    it 'warns once below the line and uses the other strategies' do
      with_history('echo hello') do
        session.run_command('ZSH_AUTOSUGGEST_STRATEGY=(nosuch history)')
        session.send_keys('C-l')
        session.send_string('e')
        wait_for { session.content }.to eq("echo hello\nzsh-autosuggestions: unknown strategy: nosuch")
        session.send_keys('C-u')
        session.send_keys('C-l')
        session.send_string('ec')
        wait_for { session.content }.to eq('echo hello')
        sleep 0.5
        expect(session.content).to eq('echo hello')
      end
    end
  end

  context 'in async mode' do
    it_behaves_like 'skipping it'
  end

  context 'in sync mode' do
    let(:options) { ['unset ZSH_AUTOSUGGEST_USE_ASYNC'] }

    it_behaves_like 'skipping it'
  end
end

describe 'an unknown name in ZSH_AUTOSUGGEST_COMMAND_STRATEGIES' do
  it 'is warned about' do
    with_history('git status') do
      session.run_command('typeset -gA ZSH_AUTOSUGGEST_COMMAND_STRATEGIES=(git histry)')
      session.send_keys('C-l')
      session.send_string('e')
      wait_for { session.content }.to include('zsh-autosuggestions: unknown strategy: histry')
    end
  end
end
