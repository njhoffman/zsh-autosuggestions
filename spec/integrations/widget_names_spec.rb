# Widgets may have any name; their wrappers must still run them, and binding
# again must not wrap them a second time (#585, #653)
describe 'a widget with an unusual name' do
  ['wid-é', 'x$y', 'a b', 'br[ack]et'].each_with_index do |name, i|
    context "named #{name}" do
      # The name inside double quotes in the test shell
      let(:quoted) { name.gsub('$', '\\$') }

      let(:after_sourcing) do
        -> do
          session.run_command(%(f#{i}() { BUFFER+=X }; zle -N "#{quoted}" f#{i}; bindkey ^T "#{quoted}"))
          session.run_command('_zsh_autosuggest_bind_widgets; _zsh_autosuggest_bind_widgets')
        end
      end

      it 'is wrapped once and still runs' do
        session.run_command(%(n="#{quoted}"; print -r -- "w=$widgets[$n]"))
        wait_for { session.content }.to include(%(w=user:_zsh_autosuggest_bound_1_#{name}))
        session.clear_screen
        with_history('echo Xyz') do
          session.send_string('echo ')
          session.send_keys('C-t')
          wait_for { session.content }.to eq('echo Xyz')
        end
      end
    end
  end
end
