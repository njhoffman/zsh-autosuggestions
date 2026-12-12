# run-help and which-command push the line and run a command named after the
# widget, so they stay unwrapped; the suggestion must not be drawn after the
# line they run (#854)
describe 'a widget that finishes the line without being wrapped' do
  let(:after_sourcing) do
    -> do
      # Separate lines: an alias is expanded while its line is parsed
      session.run_command('unalias run-help 2>/dev/null')
      session.run_command('run-help() { print -r -- "help for $1" }')
    end
  end

  it 'which-command shows the line without the suggestion' do
    with_history('ls -la') do
      session.send_string('ls -l')
      wait_for { session.content }.to eq('ls -la')
      session.send_keys('escape', '?')
      wait_for { session.content }.to start_with("which-command ls\n")
      expect(session.content).not_to include('lsa')
    end
  end

  it 'run-help shows the line without the suggestion' do
    with_history('git status') do
      session.send_string('git st')
      wait_for { session.content }.to eq('git status')
      session.send_keys('escape', 'h')
      wait_for { session.content }.to start_with("run-help git\nhelp for git")
    end
  end
end
