# The README's advice for widgets that call autosuggest-* widgets (#716, #717)
describe 'a widget that calls autosuggest-clear' do
  let(:define) do
    -> do
      session.run_command('my-clear() { zle autosuggest-clear }; zle -N my-clear; bindkey ^T my-clear')
    end
  end

  context 'when it is wrapped' do
    let(:after_sourcing) { define }

    it 'gets the suggestion put back by its wrapper' do
      with_history('echo hello') do
        session.send_string('echo h')
        wait_for { session.content }.to eq('echo hello')
        session.send_keys('C-t')
        session.sync
        sleep 0.3
        expect(session.content).to eq('echo hello')
      end
    end
  end

  context 'when it is in ZSH_AUTOSUGGEST_IGNORE_WIDGETS before it is created' do
    let(:after_sourcing) do
      -> do
        session.run_command('ZSH_AUTOSUGGEST_IGNORE_WIDGETS+=(my-clear)')
        define.call
      end
    end

    it 'clears the suggestion' do
      with_history('echo hello') do
        session.send_string('echo h')
        wait_for { session.content }.to eq('echo hello')
        session.send_keys('C-t')
        wait_for { session.content }.to eq('echo h')
      end
    end
  end
end
