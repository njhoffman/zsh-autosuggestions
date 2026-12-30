# Shell options a user may have set, before or after loading the plugin.
# The plugin's own code must not depend on them.
describe 'with user shell options' do
  shared_examples 'a working plugin' do
    it 'shows and accepts a suggestion' do
      with_history('echo hello world') do
        session.send_string('echo h')
        wait_for { session.content }.to eq('echo hello world')

        session.send_keys('C-e')
        wait_for { session.cursor }.to eq([16, 0])
        expect(session.content).to eq('echo hello world')
      end
    end

    it 'partially accepts a suggestion' do
      with_history('echo hello world') do
        session.send_string('echo h')
        wait_for { session.content }.to eq('echo hello world')

        session.send_keys('M-f')
        wait_for { session.cursor }.to eq([11, 0])
        expect(session.content).to eq('echo hello world')

        session.send_keys('C-e', 'enter')
        wait_for { session.content }.to end_with("\nhello world")
      end
    end

    it 'falls back to the next strategy' do
      with_history('echo hello world') do
        session.run_command('_zsh_autosuggest_strategy_nothing() { }; ZSH_AUTOSUGGEST_STRATEGY=(nothing history)')
        session.clear_screen
        session.send_string('echo h')
        wait_for { session.content }.to eq('echo hello world')
      end
    end
  end

  %w[KSH_ARRAYS NOUNSET FORCE_FLOAT POSIX_IDENTIFIERS WARN_CREATE_GLOBAL WARN_NESTED_VAR].each do |option|
    context "when #{option} is set before loading" do
      let(:before_sourcing) { -> { session.run_command("setopt #{option}") } }

      it_behaves_like 'a working plugin'
    end

    context "when #{option} is set after loading" do
      let(:options) { ["setopt #{option}"] }

      it_behaves_like 'a working plugin'
    end
  end
end

describe 'sourcing the plugin inside a function' do
  it 'prints no warnings under WARN_CREATE_GLOBAL and WARN_NESTED_VAR' do
    require 'open3'
    script = 'setopt WARN_CREATE_GLOBAL WARN_NESTED_VAR; load() { source ./zsh-autosuggestions.zsh }; load; print -r -- $ZSH_AUTOSUGGEST_STRATEGY'
    out, err, = Open3.capture3({ 'HISTFILE' => '' }, TerminalSession::ZSH_BIN, '-f', '-c', script)
    expect(err).to eq('')
    expect(out).to eq("history\n")
  end
end

# The widgets that fetch outside the modify path (toggle, Down back to an empty
# line) ran with these options, and a helper's false status stopped them
describe 'with options that act on a false status' do
  shared_examples 'fetching outside typing' do
    it 'suggests again when toggled back on' do
      with_history('echo hello world') do
        session.run_command('bindkey "^T" autosuggest-toggle')
        session.clear_screen
        session.send_string('echo h')
        wait_for { session.content }.to eq('echo hello world')

        session.send_keys('C-t')
        wait_for { session.content }.to eq('echo h')
        session.send_keys('C-t')
        wait_for { session.content }.to eq('echo hello world')
      end
    end

    context 'with ZSH_AUTOSUGGEST_EMPTY_BUFFER' do
      let(:options) { super() + ['ZSH_AUTOSUGGEST_EMPTY_BUFFER='] }

      it 'suggests again after Down back to the empty line' do
        with_history('echo older', 'echo last') do
          wait_for { session.content }.to eq('echo last')
          session.send_keys('Up')
          wait_for { session.cursor }.to eq([9, 0])
          session.send_keys('Down')
          wait_for { session.cursor }.to eq([0, 0])
          wait_for { session.content }.to eq('echo last')
        end
      end
    end
  end

  %w[ERR_RETURN ERR_EXIT NO_UNSET].each do |option|
    context "when #{option} is set" do
      let(:options) { ["setopt #{option}"] }

      it_behaves_like 'fetching outside typing'
    end
  end

  # A widget that fails only beeps when zle runs it; in the plugin's
  # wrappers a failing zle call was a failing command
  context 'when ERR_EXIT is set' do
    let(:options) { ['setopt ERR_EXIT', "bindkey '^X' history-search-backward"] }

    it 'keeps the shell when a wrapped widget fails' do
      with_history('echo hello world') do
        session.send_string('zzzq')
        session.send_keys('C-x').sync
        session.send_keys('C-u').send_string('echo h')
        wait_for { session.content }.to eq('echo hello world')
      end
    end
  end

  context 'when ERR_RETURN is set' do
    let(:options) { ['setopt ERR_RETURN', "bindkey '^X' vi-backward-char"] }

    it 'keeps the suggestion when a wrapped widget fails' do
      with_history('echo hello world') do
        session.send_string('ec')
        wait_for { session.content }.to eq('echo hello world')
        session.send_keys('C-a', 'C-x').sync
        sleep 0.3
        expect(session.content).to eq('echo hello world')
      end
    end

    it 'leaves the options set as they were' do
      session.send_keys('C-a', 'C-x').sync
      session.run_command('print -r -- opts=$options[errreturn]')
      wait_for { session.content }.to end_with('opts=on')
    end
  end
end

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
