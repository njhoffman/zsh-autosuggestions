require 'shellwords'

# The user's options apply while the plugin file is read: it loads under
# zsh's own and leaves the user's set
describe 'sourcing the plugin with options set' do
  %w[ERR_EXIT ERR_RETURN IGNORE_CLOSE_BRACES SH_GLOB CSH_JUNKIE_QUOTES].each do |option|
    it "loads in full under #{option}, and keeps it set" do
      check = "setopt #{option}; source zsh-autosuggestions.zsh; " \
              'print -r -- loaded=${+widgets[autosuggest-accept]}${+functions[_zsh_autosuggest_start]} ' \
              "opt=${options[#{option.downcase.delete('_')}]}"
      session.run_command("#{TerminalSession::ZSH_BIN} -fi -c #{Shellwords.escape(check)}; print -r -- status=$?")
      wait_for { session.content }.to match(/^status=\d+$/)
      expect(session.content).to include('loaded=11 opt=on')
      expect(session.content).to include('status=0')
    end
  end
end
