describe 'ZSH_AUTOSUGGEST_COMMAND_STRATEGIES' do
  let(:after_sourcing) do
    -> do
      session.
        run_command('_zsh_autosuggest_strategy_gitty() { suggestion="${1}from gitty" }').
        run_command('typeset -gA ZSH_AUTOSUGGEST_COMMAND_STRATEGIES=(git-x gitty)').
        clear_screen
    end
  end

  [['unset ZSH_AUTOSUGGEST_USE_ASYNC'], []].each do |async|
    context(async.empty? ? 'asynchronously' : 'synchronously') do
      let(:options) { async }

      it 'uses the strategies set for a command once its name is complete' do
        with_history('git-x from history') do
          session.send_string('git-x ')
          wait_for { session.content }.to eq('git-x from gitty')
        end
      end

      it 'uses ZSH_AUTOSUGGEST_STRATEGY while the name is still being typed' do
        with_history('git-x from history') do
          session.send_string('git-x')
          wait_for { session.content }.to eq('git-x from history')
        end
      end

      it 'uses ZSH_AUTOSUGGEST_STRATEGY for other commands' do
        with_history('echo from history') do
          session.send_string('echo ')
          wait_for { session.content }.to eq('echo from history')
        end
      end
    end
  end
end
