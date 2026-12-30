# history-search-end widgets search with the text before the cursor, which
# they keep between calls; they must stay clear widgets (#619)
describe 'the history-beginning-search-*-end widgets' do
  let(:after_sourcing) do
    -> do
      session.run_command('autoload -Uz history-search-end')
      session.run_command('zle -N history-beginning-search-backward-end history-search-end')
      session.run_command('bindkey ^P history-beginning-search-backward-end')
    end
  end

  it 'step back through the matches without a suggestion' do
    with_history('ls foo', 'ls foo bar') do
      session.send_string('ls')
      wait_for { session.content }.to eq('ls foo bar')
      session.send_keys('C-p')
      wait_for { session.content(esc_seqs: true) }.to eq('ls foo bar')
      session.send_keys('C-p')
      wait_for { session.content(esc_seqs: true) }.to eq('ls foo')
      session.sync
      sleep 0.3
      expect(session.content(esc_seqs: true)).to eq('ls foo')
    end
  end

  context 'when they are taken out of the clear widgets' do
    let(:options) { ['ZSH_AUTOSUGGEST_CLEAR_WIDGETS=(${ZSH_AUTOSUGGEST_CLEAR_WIDGETS:#*-end})'] }

    it 'show the newer entry as a suggestion' do
      with_history('ls foo', 'ls foo bar') do
        session.send_string('ls')
        wait_for { session.content }.to eq('ls foo bar')
        # The screen read the same before the keys: wait until they ran
        session.send_keys('C-p', 'C-p').sync
        wait_for { session.content(esc_seqs: true) }.to match(/\Als foo\e\[[0-9]+m bar/)
        expect(session.content).to eq('ls foo bar')
      end
    end
  end
end
