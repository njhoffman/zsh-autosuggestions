# A leading space marks a command to keep out of history (HIST_IGNORE_SPACE):
# suggest nothing for it (#558, #480, #553)
describe 'a command line that starts with whitespace' do
  shared_examples 'no suggestion' do
    it 'gets no suggestion' do
      with_history(' echo secret', 'echo hello') do
        session.send_string(' ec')
        sleep 1
        expect(session.content).to eq('ec') # content strips the leading space
        session.send_keys('C-a', 'C-d')
        wait_for { session.content }.to eq('echo hello')
      end
    end

    it 'gets none from autosuggest-fetch either' do
      session.run_command('bindkey ^T autosuggest-fetch')
      session.clear_screen
      with_history(' echo secret') do
        session.send_string(' ec')
        session.send_keys('C-t')
        sleep 1
        expect(session.content).to eq('ec') # content strips the leading space
      end
    end
  end

  context 'in async mode' do
    it_behaves_like 'no suggestion'
  end

  context 'in sync mode' do
    let(:options) { ['unset ZSH_AUTOSUGGEST_USE_ASYNC'] }

    it_behaves_like 'no suggestion'
  end
end
