describe 'a custom partial-accept widget that calls a wrapped widget' do
  let(:options) do
    [
      'my-forward-word() { zle forward-word }',
      'zle -N my-forward-word',
      'bindkey "^X^W" my-forward-word',
      'ZSH_AUTOSUGGEST_PARTIAL_ACCEPT_WIDGETS+=(my-forward-word)'
    ]
  end

  it 'accepts the last word once' do
    with_history('echo hello world') do
      session.send_string('echo hello ')
      wait_for { session.content }.to eq('echo hello world')

      session.send_keys('C-x', 'C-w')
      wait_for { session.cursor }.to eq([16, 0])
      expect(session.content).to eq('echo hello world')

      session.send_keys('C-e', 'enter')
      wait_for { session.content }.to end_with("\nhello world")
    end
  end
end
