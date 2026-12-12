describe 'the `autosuggest-disable` widget' do
  before do
    session.run_command('bindkey ^B autosuggest-disable')
  end

  it 'disables suggestions and clears the suggestion' do
    with_history('echo hello') do
      session.send_string('echo')
      wait_for { session.content }.to eq('echo hello')

      session.send_keys('C-b')
      wait_for { session.content }.to eq('echo')

      session.send_string(' h')
      sleep 1
      expect(session.content).to eq('echo h')
    end
  end

  context 'when a wrapped widget fails' do
    let(:after_sourcing) do
      -> do
        session.run_command('fail-widget() { BUFFER+=x; return 1 }; zle -N fail-widget')
        session.run_command('probe() { zle fail-widget; BUFFER="status=$?" }; zle -N probe; bindkey ^T probe')
      end
    end

    it 'still reports the failure while suggestions are disabled' do
      session.clear_screen
      session.send_keys('C-b')
      session.send_keys('C-t')
      wait_for { session.content }.to eq('status=1')
    end
  end
end
