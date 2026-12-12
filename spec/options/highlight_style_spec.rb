describe 'a displayed suggestion' do
  it 'is shown in the default style' do
    with_history('echo hello') do
      session.send_string('echo ')
      wait_for { session.content(esc_seqs: true) }.to eq("echo \e[90mhello\e[39m")
    end
  end

  describe 'when ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE is set to a zle_highlight string' do
    let(:options) { ['ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="fg=5,underline"'] }

    it 'is shown in the specified style' do
      with_history('echo hello') do
        session.send_string('echo ')
        wait_for { session.content(esc_seqs: true) }.to eq("echo \e[4m\e[35mhello\e[0m")
      end
    end
  end
end
