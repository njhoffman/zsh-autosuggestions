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
    end
  end
end
