# zle -A after the first bind: the copy's function is a wrapper or an
# autosuggest-* function, and wrapping it again made it call an original
# saved under its own name, which doesn't exist
describe 'a widget copied with zle -A after the first prompt' do
  it 'works as the wrapped widget it copies' do
    session.run_command("zle -A backward-kill-word my-bkw; bindkey '^X' my-bkw").clear_screen
    session.send_string('echo foo bar').send_keys('C-x')
    wait_for { session.content }.to eq('echo foo')
  end

  it 'works as the autosuggest widget it copies' do
    with_history('echo hello world') do
      session.run_command("zle -A autosuggest-accept my-accept; bindkey '^X' my-accept").clear_screen
      session.send_string('echo h')
      wait_for { session.content }.to eq('echo hello world')
      session.send_keys('C-x')
      wait_for { session.cursor }.to eq([16, 0])
      expect(session.content).to eq('echo hello world')
    end
  end
end
