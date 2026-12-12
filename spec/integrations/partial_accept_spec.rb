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

# The README's recipe for accepting one character at a time
describe 'forward-char moved from the accept to the partial-accept widgets' do
  let(:options) do
    [
      'ZSH_AUTOSUGGEST_ACCEPT_WIDGETS=(${ZSH_AUTOSUGGEST_ACCEPT_WIDGETS:#forward-char})',
      'ZSH_AUTOSUGGEST_PARTIAL_ACCEPT_WIDGETS+=(forward-char)'
    ]
  end

  it 'accepts one character of the suggestion' do
    with_history('echo hello') do
      session.send_string('echo ')
      wait_for { session.content }.to eq('echo hello')
      session.send_keys('C-f')
      wait_for { session.cursor }.to eq([6, 0])
      session.send_keys('C-f')
      wait_for { session.cursor }.to eq([7, 0])
      expect(session.content).to eq('echo hello')
      # Run the buffer alone (accept-line drops the suggestion) to see it
      session.send_keys('C-a')
      session.send_string('print -r -- ')
      session.send_keys('enter')
      wait_for { session.content }.to end_with("\necho he")
    end
  end
end
