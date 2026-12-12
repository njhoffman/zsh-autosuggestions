# Regressions found by the 2026-12-12 review
describe 'with NO_UNSET set' do
  context 'and ZSH_AUTOSUGGEST_EMPTY_BUFFER' do
    let(:options) { ['setopt NO_UNSET', 'ZSH_AUTOSUGGEST_EMPTY_BUFFER=1'] }

    it 'suggests at a new prompt without errors' do
      with_history('echo last') do
        wait_for { session.content }.to eq('echo last')
      end
    end
  end

  context 'and (completion history)' do
    let(:options) { ['setopt NO_UNSET', 'unset ZSH_AUTOSUGGEST_USE_ASYNC', 'ZSH_AUTOSUGGEST_STRATEGY=(completion history)'] }

    it 'falls back to history when completion has nothing' do
      with_history('zas-nosuchcmd --flag') do
        session.send_string('zas-nosuchcmd -')
        wait_for { session.content }.to eq('zas-nosuchcmd --flag')
      end
    end
  end
end

describe 'an empty buffer in vi command mode with ZSH_AUTOSUGGEST_EMPTY_BUFFER' do
  let(:options) { ['ZSH_AUTOSUGGEST_EMPTY_BUFFER=1', 'bindkey -v', 'KEYTIMEOUT=1'] }

  it 'accepts the suggestion with l' do
    with_history('echo last') do
      wait_for { session.content }.to eq('echo last')
      session.send_keys('escape')
      sleep 0.3
      session.send_keys('l')
      session.send_keys('enter')
      wait_for { session.content }.to match(/\Aecho last\nlast/)
    end
  end
end

describe 'the completion capture widget' do
  it 'is not wrapped by the plugin' do
    session.run_command('print -r -- ${widgets[_zsh_autosuggest_capture_completion]}')
    wait_for { session.content }.to include('user:_zsh_autosuggest_capture_completion_widget')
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
