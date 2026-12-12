describe 'automatic widget re-binding' do
  # Counts the binds after the first one, which runs before the counter is in place
  let(:after_sourcing) do
    -> do
      session.run_command('typeset -gi binds=0; functions[_zsh_autosuggest_bind_widgets]="(( ++binds )); $functions[_zsh_autosuggest_bind_widgets]"')
    end
  end

  it 'does not bind again when nothing has changed' do
    3.times { session.run_command('true') }
    session.clear_screen
    session.run_command('print binds=$binds')
    wait_for { session.content }.to end_with('binds=0')
  end

  it 'binds again when a widget list changes' do
    session.run_command('true')
    session.run_command('ZSH_AUTOSUGGEST_CLEAR_WIDGETS+=(my-widget)')
    session.clear_screen
    session.run_command('print binds=$binds')
    wait_for { session.content }.to end_with('binds=1')
  end

  it 'binds again when another plugin wraps a widget' do
    session.run_command('true')
    session.run_command('my-forward-char() { zle .forward-char }; zle -N forward-char my-forward-char')
    session.clear_screen
    session.run_command('print binds=$binds')
    wait_for { session.content }.to end_with('binds=1')
  end
end
