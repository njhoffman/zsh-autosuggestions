require 'fileutils'
require 'tmpdir'

describe 'the `completion` suggestion strategy' do
  let(:options) { ['ZSH_AUTOSUGGEST_STRATEGY=completion'] }
  let(:before_sourcing) do
    -> do
      session.
        run_command('autoload compinit && compinit -D').
        run_command('_foo() { compadd bar; compadd bat }').
        run_command('_num() { compadd two; compadd three }').
        run_command('compdef _foo baz').
        run_command('compdef _num one')
    end
  end

  it 'suggests the first completion result' do
    session.send_string('baz ')
    wait_for { session.content }.to eq('baz bar')
  end

  context 'when it is followed by the history strategy' do
    let(:options) { ['ZSH_AUTOSUGGEST_STRATEGY=(completion history)'] }

    it 'falls back to history when there is no completion' do
      with_history('baz xyz') do
        session.send_string('baz x')
        wait_for { session.content }.to eq('baz xyz')
      end
    end
  end

  # A completer slower than the limit (#700)
  [['unset ZSH_AUTOSUGGEST_USE_ASYNC'], []].each do |async|
    context("with a slow completer, #{async.empty? ? 'asynchronously' : 'synchronously'}") do
      let(:slow) { ['_zasslow() { sleep 2; compadd zzslowword }', 'compdef _zasslow zasslow'] }

      context 'with ZSH_AUTOSUGGEST_COMPLETION_TIMEOUT' do
        let(:options) { async + slow + ['ZSH_AUTOSUGGEST_STRATEGY=(completion history)', 'ZSH_AUTOSUGGEST_COMPLETION_TIMEOUT=0.3'] }

        it 'gives way to the next strategy once the time is up' do
          with_history('zasslow zzhist') do
            started = Time.now
            session.send_string('zasslow z')
            wait_for { session.content }.to eq('zasslow zzhist')
            expect(Time.now - started).to be < 1.8
          end
        end
      end

      context 'with ZSH_AUTOSUGGEST_COMPLETION_TIMEOUT=0' do
        let(:options) { async + slow + ['ZSH_AUTOSUGGEST_STRATEGY=(completion history)', 'ZSH_AUTOSUGGEST_COMPLETION_TIMEOUT=0'] }

        it 'waits for the completion' do
          with_history('zasslow zzhist') do
            session.send_string('zasslow z')
            wait(6).for { session.content }.to eq('zasslow zzslowword')
          end
        end
      end
    end
  end

  [['unset ZSH_AUTOSUGGEST_USE_ASYNC'], []].each do |async|
    context("with ZSH_AUTOSUGGEST_COMPLETION_UNAMBIGUOUS, #{async.empty? ? 'asynchronously' : 'synchronously'}") do
      let(:options) do
        async + ['ZSH_AUTOSUGGEST_STRATEGY=completion', 'ZSH_AUTOSUGGEST_COMPLETION_UNAMBIGUOUS=1',
                 '_dirs3() { compadd Desktop Downloads Download-old }', 'compdef _dirs3 go']
      end

      it 'suggests nothing while the matches share nothing more' do
        session.send_string('go D')
        sleep 1
        expect(session.content).to eq('go D')
      end

      it 'suggests what the matches share' do
        session.send_string('go Do')
        wait_for { session.content }.to eq('go Download')
      end

      it 'suggests a single match whole' do
        session.send_string('go De')
        wait_for { session.content }.to eq('go Desktop')
      end
    end
  end

  it 'does not add extra carriage returns when prefix has a line feed' do
    session.send_string('baz \\').send_keys('C-v', 'C-j')
    wait_for { session.content }.to eq("baz \\\nbar")
  end

  context 'when `_complete` is aliased' do
    let(:before_sourcing) do
      -> do
        session.
          run_command('autoload compinit && compinit -D').
          run_command('_foo() { compadd bar; compadd bat }').
          run_command('compdef _foo baz').
          run_command('alias _complete=_complete')
      end
    end

    it 'suggests the first completion result' do
      session.send_string('baz ')
      wait_for { session.content }.to eq('baz bar')
    end
  end

  context 'when ZSH_AUTOSUGGEST_COMPLETION_IGNORE is set to a pattern' do
    let(:options) { ['ZSH_AUTOSUGGEST_STRATEGY=completion', 'ZSH_AUTOSUGGEST_COMPLETION_IGNORE="one *"'] }

    it 'makes suggestions when the buffer does not match the pattern' do
      session.send_string('baz ')
      wait_for { session.content }.to eq('baz bar')
    end

    it 'does not make suggestions when the buffer matches the pattern' do
      session.send_string('one t')
      sleep 1
      expect(session.content).to eq('one t')
    end
  end

  context 'when ^J is bound to a widget with side effects' do
    let(:marker) { File.join(Dir.tmpdir, "zsh-autosuggest-ctrl-j-#{SecureRandom.hex(4)}") }
    let(:options) do
      [
        'ZSH_AUTOSUGGEST_STRATEGY=completion',
        'ZSH_AUTOSUGGEST_USE_ASYNC=',
        "mark() { print -n > #{marker} }",
        'zle -N mark',
        'bindkey "^J" mark'
      ]
    end

    after { File.delete(marker) if File.exist?(marker) }

    it 'does not run it while capturing completions' do
      session.send_string('baz ')
      wait_for { session.content }.to eq('baz bar')
      sleep 0.5
      expect(File.exist?(marker)).to be(false)
    end
  end

  context 'when async mode is enabled' do
    let(:options) { ['ZSH_AUTOSUGGEST_USE_ASYNC=true', 'ZSH_AUTOSUGGEST_STRATEGY=completion'] }

    it 'suggests the first completion result' do
      session.send_string('baz ')
      wait_for { session.content }.to eq('baz bar')
    end

    it 'does not add extra carriage returns when prefix has a line feed' do
      session.send_string('baz \\').send_keys('C-v', 'C-j')
      wait_for { session.content }.to eq("baz \\\nbar")
    end
  end
end

describe 'the completion capture widget' do
  it 'is not wrapped by the plugin' do
    session.run_command('print -r -- ${widgets[_zsh_autosuggest_capture_completion]}')
    wait_for { session.content }.to include('user:_zsh_autosuggest_capture_completion_widget')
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

describe 'the completion strategy without compinit' do
  let(:options) { ['ZSH_AUTOSUGGEST_STRATEGY=(completion history)'] }

  it 'suggests nothing, so the next strategy answers' do
    with_history('echo from-history') do
      session.send_string('echo f')
      wait_for { session.content }.to eq('echo from-history')
    end
  end
end
