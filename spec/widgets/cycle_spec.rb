describe 'the autosuggest-next and autosuggest-previous widgets' do
  let(:after_sourcing) do
    -> do
      session.
        run_command('bindkey "^N" autosuggest-next').
        run_command('bindkey "^P" autosuggest-previous').
        run_command('bindkey "^O" autosuggest-clear').
        clear_screen
    end
  end

  # Most recent last; 'echo two' twice, so it comes once
  let(:history) { ['echo one', 'echo two', 'ls', 'echo three', 'echo two'] }

  [['unset ZSH_AUTOSUGGEST_USE_ASYNC'], []].each do |async|
    context(async.empty? ? 'asynchronously' : 'synchronously') do
      let(:options) { async }

      it 'steps to older matches, each once, and wraps around' do
        with_history(*history) do
          session.send_string('echo ')
          wait_for { session.content }.to eq('echo two')
          session.send_keys('C-n')
          wait_for { session.content }.to eq('echo three')
          session.send_keys('C-n')
          wait_for { session.content }.to eq('echo one')
          session.send_keys('C-n')
          wait_for { session.content }.to eq('echo two')
        end
      end

      it 'steps back with autosuggest-previous' do
        with_history(*history) do
          session.send_string('echo ')
          wait_for { session.content }.to eq('echo two')
          session.send_keys('C-p')
          wait_for { session.content }.to eq('echo one')
        end
      end

      it 'accepts the chosen suggestion' do
        with_history(*history) do
          session.send_string('echo ')
          wait_for { session.content }.to eq('echo two')
          session.send_keys('C-n', 'C-e', 'enter')
          wait_for { session.content }.to match(/\Aecho three\nthree$/)
        end
      end

      it 'starts at the newest match when nothing is shown' do
        with_history(*history) do
          session.send_string('echo ')
          wait_for { session.content }.to eq('echo two')
          session.send_keys('C-o')
          wait_for { session.content }.to eq('echo')
          session.send_keys('C-n')
          wait_for { session.content }.to eq('echo two')
        end
      end

      it 'starts at the oldest match going back when nothing is shown' do
        with_history(*history) do
          session.send_string('echo ')
          wait_for { session.content }.to eq('echo two')
          session.send_keys('C-o')
          wait_for { session.content }.to eq('echo')
          session.send_keys('C-p')
          wait_for { session.content }.to eq('echo one')
        end
      end

      it 'starts over after typing' do
        with_history(*history) do
          session.send_string('echo ')
          wait_for { session.content }.to eq('echo two')
          session.send_keys('C-n')
          wait_for { session.content }.to eq('echo three')
          session.send_string('o')
          wait_for { session.content }.to eq('echo one')
          session.send_keys('C-n')
          session.sync
          expect(session.content).to eq('echo one')
        end
      end
    end
  end
end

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
