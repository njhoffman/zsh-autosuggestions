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
          sleep 0.5
          expect(session.content).to eq('echo one')
        end
      end
    end
  end
end
