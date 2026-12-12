require 'fileutils'
require 'tmpdir'

# Behavior the README documents that no other spec covered (TODO.md "Spec gaps")
describe 'cycling with autosuggest-next' do
  let(:after_sourcing) do
    -> { session.run_command('bindkey "^N" autosuggest-next').run_command('bindkey "^B" autosuggest-disable').clear_screen }
  end

  context 'with ZSH_AUTOSUGGEST_HISTORY_IGNORE' do
    let(:options) { ['ZSH_AUTOSUGGEST_HISTORY_IGNORE="echo secret*"'] }

    it 'skips ignored entries' do
      with_history('echo one', 'echo secret x', 'echo two') do
        session.send_string('echo ')
        wait_for { session.content }.to eq('echo two')
        session.send_keys('C-n')
        wait_for { session.content }.to eq('echo one')
        session.send_keys('C-n')
        wait_for { session.content }.to eq('echo two')
      end
    end
  end

  context 'with ZSH_AUTOSUGGEST_CASE_INSENSITIVE' do
    let(:options) { ['ZSH_AUTOSUGGEST_CASE_INSENSITIVE=1'] }

    it 'includes matches in any case' do
      with_history('ECHO up', 'echo low') do
        session.send_string('echo ')
        wait_for { session.content }.to eq('echo low')
        session.send_keys('C-n')
        wait_for { session.content }.to eq('echo up')
      end
    end
  end

  context 'with ZSH_AUTOSUGGEST_EXISTING_PATHS' do
    let(:options) { ['ZSH_AUTOSUGGEST_EXISTING_PATHS=1'] }

    it 'skips commands naming a missing path' do
      with_history('cat /etc/hostname', 'cat /zas-gone/x', 'cat /etc/hosts') do
        session.send_string('cat ')
        wait_for { session.content }.to eq('cat /etc/hosts')
        session.send_keys('C-n')
        wait_for { session.content }.to eq('cat /etc/hostname')
        session.send_keys('C-n')
        wait_for { session.content }.to eq('cat /etc/hosts')
      end
    end
  end

  it 'does nothing while suggestions are disabled' do
    with_history('echo one', 'echo two') do
      session.send_string('echo ')
      wait_for { session.content }.to eq('echo two')
      session.send_keys('C-b')
      wait_for { session.content }.to eq('echo')
      session.send_keys('C-n')
      sleep 0.5
      expect(session.content).to eq('echo')
    end
  end

  it 'does nothing on a line that starts with a space' do
    with_history('echo one', 'echo two') do
      session.send_string(' echo ')
      sleep 0.5
      session.send_keys('C-n')
      sleep 0.5
      expect(session.content).to eq('echo')
    end
  end
end

describe 'ZSH_AUTOSUGGEST_EXISTING_PATHS with other strategies' do
  context 'when a custom strategy names a missing path' do
    let(:options) do
      ['ZSH_AUTOSUGGEST_EXISTING_PATHS=1',
       '_zsh_autosuggest_strategy_gone() { typeset -g suggestion="${1}/zas-gone/x" }',
       'ZSH_AUTOSUGGEST_STRATEGY=(gone history)']
    end

    it 'gives way to the next strategy' do
      with_history('cat /etc/hostname') do
        session.send_string('cat ')
        wait_for { session.content }.to eq('cat /etc/hostname')
      end
    end
  end

  context 'with ~ paths' do
    let(:options) { ['ZSH_AUTOSUGGEST_EXISTING_PATHS=1'] }

    it 'expands ~ and ~/ before checking' do
      with_history('ls ~', 'ls ~/zas-gone-dir') do
        session.send_string('ls ')
        wait_for { session.content }.to eq('ls ~')
      end
    end
  end
end

describe 'ZSH_AUTOSUGGEST_EMPTY_BUFFER' do
  context 'with ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE' do
    let(:options) { ['ZSH_AUTOSUGGEST_EMPTY_BUFFER=1', 'ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE=2'] }

    it 'suggests nothing on an empty line' do
      with_history('echo last') do
        session.run_command('true')
        session.clear_screen
        sleep 1
        expect(session.content).to eq('')
      end
    end
  end

  context 'with (completion history)' do
    let(:options) { ['ZSH_AUTOSUGGEST_EMPTY_BUFFER=1', 'ZSH_AUTOSUGGEST_STRATEGY=(completion history)'] }

    it 'suggests from history, completion having nothing for an empty line' do
      with_history('echo last') do
        session.run_command('true')
        session.clear_screen
        wait_for { session.content }.to eq('true')
      end
    end
  end
end

describe 'the autosuggest-fetch widget' do
  let(:options) { ['ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=3', 'bindkey "^F" autosuggest-fetch'] }

  it 'fetches past ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE' do
    with_history('echo hello') do
      session.send_string('echo h')
      sleep 0.5
      expect(session.content).to eq('echo h')
      session.send_keys('C-f')
      wait_for { session.content }.to eq('echo hello')
    end
  end
end

describe 'ZSH_AUTOSUGGEST_COMMAND_STRATEGIES' do
  let(:options) do
    ['_zsh_autosuggest_strategy_nothing() { }',
     'typeset -gA ZSH_AUTOSUGGEST_COMMAND_STRATEGIES=(git "nothing history")']
  end

  it 'tries the strategies set for a command in order' do
    with_history('git push', 'echo x') do
      session.send_string('git p')
      wait_for { session.content }.to eq('git push')
    end
  end

  it 'warns about an unknown name once and uses the others' do
    with_history('make test') do
      session.run_command('ZSH_AUTOSUGGEST_COMMAND_STRATEGIES[make]="nosuch history"')
      session.send_keys('C-l')
      session.send_string('make t')
      wait_for { session.content }.to eq("make test\nzsh-autosuggestions: unknown strategy: nosuch")
      session.send_keys('C-u')
      session.send_keys('C-l')
      session.send_string('make t')
      wait_for { session.content }.to eq('make test')
      sleep 0.5
      expect(session.content).to eq('make test')
    end
  end
end

describe 'ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME' do
  let(:options) do
    ['ZSH_AUTOSUGGEST_COMPLETIONS_PTY_NAME=zas_custom_pty', 'ZSH_AUTOSUGGEST_STRATEGY=completion',
     'autoload -Uz compinit && compinit -u -d /dev/null']
  end
  let(:dir) { Dir.mktmpdir.tap { |d| FileUtils.mkdir_p(File.join(d, 'somedir_unique')) } }
  let(:after_sourcing) { -> { session.run_command("cd #{dir}").clear_screen } }

  after { FileUtils.rm_rf(dir) }

  it 'names the completion pty and still completes' do
    session.send_string('ls somedir_u')
    wait_for { session.content }.to eq('ls somedir_unique/')
  end
end
