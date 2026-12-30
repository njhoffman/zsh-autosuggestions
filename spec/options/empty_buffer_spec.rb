describe 'ZSH_AUTOSUGGEST_EMPTY_BUFFER' do
  context 'when unset' do
    it 'suggests nothing at a new prompt' do
      with_history('echo last') do
        sleep 1
        expect(session.content).to eq('')
      end
    end
  end

  [['unset ZSH_AUTOSUGGEST_USE_ASYNC'], []].each do |async|
    context(async.empty? ? 'when set, asynchronously' : 'when set, synchronously') do
      let(:options) { ['ZSH_AUTOSUGGEST_EMPTY_BUFFER=1'] + async }

      it 'suggests at a new prompt' do
        with_history('echo older', 'echo last') do
          wait_for { session.content }.to eq('echo last')
        end
      end

      it 'suggests again when the buffer is emptied' do
        with_history('echo older', 'echo last') do
          session.send_string('e')
          wait_for { session.content }.to eq('echo last')
          session.send_string('cho o')
          wait_for { session.content }.to eq('echo older')
          session.send_keys(*['BSpace'] * 6)
          wait_for { session.content }.to eq('echo last')
        end
      end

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

      it 'keeps the suggestion on Down at the empty line' do
        with_history('echo older', 'echo last') do
          wait_for { session.content }.to eq('echo last')
          session.send_keys('Down').sync
          sleep 0.3
          expect(session.content).to eq('echo last')
        end
      end

      it 'accepts the suggestion' do
        with_history('echo last') do
          wait_for { session.content }.to eq('echo last')
          session.send_keys('C-e', 'enter')
          wait_for { session.content }.to match(/\Aecho last\nlast\n/)
        end
      end

      it 'runs nothing on Enter without accepting' do
        with_history('echo last') do
          wait_for { session.content }.to eq('echo last')
          session.send_keys('enter')
          sleep 0.5
          expect(session.content).not_to include("\nlast")
        end
      end

      it 'clears the suggestion with autosuggest-clear' do
        with_history('echo last') do
          session.run_command('bindkey "^T" autosuggest-clear').clear_screen
          wait_for { session.content }.to eq('bindkey "^T" autosuggest-clear')
          session.send_keys('C-t').sync
          sleep 0.3
          expect(session.content).to eq('')
        end
      end

      it 'leaves the line Enter finished empty' do
        with_history('echo last') do
          wait_for { session.content }.to eq('echo last')
          session.send_keys('enter')
          wait_for { session.cursor }.to eq([0, 1])
          wait_for { session.content }.to eq('echo last')
        end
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
