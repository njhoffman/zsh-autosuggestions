describe 'ZSH_AUTOSUGGEST_HIGHLIGHT_STYLES' do
  let(:after_sourcing) do
    -> do
      session.
        run_command('_zsh_autosuggest_strategy_other() { [[ "other one" == $1* ]] && suggestion="other one" }').
        run_command('typeset -gA ZSH_AUTOSUGGEST_HIGHLIGHT_STYLES=(other fg=5)').
        run_command('ZSH_AUTOSUGGEST_STRATEGY=(history other)').
        clear_screen
    end
  end

  [['unset ZSH_AUTOSUGGEST_USE_ASYNC'], []].each do |async|
    context(async.empty? ? 'asynchronously' : 'synchronously') do
      let(:options) { async }

      it 'shows a suggestion in the style set for its strategy' do
        session.send_string('other ')
        wait_for { session.content(esc_seqs: true) }.to eq("other \e[35mone\e[39m")
      end

      it 'keeps the style while typing into the suggestion' do
        session.send_string('other ')
        wait_for { session.content(esc_seqs: true) }.to eq("other \e[35mone\e[39m")
        session.send_string('o')
        wait_for { session.content(esc_seqs: true) }.to eq("other o\e[35mne\e[39m")
      end

      it 'keeps the style after a partial accept' do
        session.run_command('_zsh_autosuggest_strategy_other() { [[ "other one two" == $1* ]] && suggestion="other one two" }')
        session.clear_screen
        session.send_string('other ')
        wait_for { session.content(esc_seqs: true) }.to eq("other \e[35mone two\e[39m")
        session.send_keys('M-f')
        wait_for { session.content(esc_seqs: true) }.to eq("other one \e[35mtwo\e[39m")
      end

      it 'uses ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE for a strategy with no style' do
        with_history('echo hello') do
          session.send_string('echo ')
          wait_for { session.content(esc_seqs: true) }.to eq("echo \e[90mhello\e[39m")
        end
      end
    end
  end
end
