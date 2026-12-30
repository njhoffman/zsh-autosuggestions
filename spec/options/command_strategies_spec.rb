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

describe 'ZSH_AUTOSUGGEST_COMMAND_STRATEGIES past prefixes' do
  let(:options) do
    ['_zsh_autosuggest_strategy_gitty() { typeset -g suggestion="${1}from gitty" }',
     'typeset -gA ZSH_AUTOSUGGEST_COMMAND_STRATEGIES=(git gitty)',
     'alias g=git gp="GIT_X=1 g" loop1=loop2 loop2=loop1']
  end

  {
    'sudo git ' => 'sudo git from gitty',
    'FOO=1 git ' => 'FOO=1 git from gitty',
    'env -i A=1 git ' => 'env -i A=1 git from gitty',
    'command git ' => 'command git from gitty',
    'sudo -u root git ' => 'sudo -u root git from gitty',
    'nice -n 5 git ' => 'nice -n 5 git from gitty',
    'x=(a b) git ' => 'x=(a b) git from gitty',
    '2>/dev/null git ' => '2>/dev/null git from gitty',
    '\\git ' => '\\git from gitty',
    '"git" ' => '"git" from gitty',
    'g ' => 'g from gitty',
    'gp ' => 'gp from gitty'
  }.each do |typed, shown|
    it "uses the command's strategies for `#{typed.strip}`" do
      with_history('echo other') do
        session.send_string(typed)
        wait_for { session.content }.to eq(shown)
      end
    end
  end

  it 'keeps the default strategies while the command name is being typed' do
    with_history('sudo gimp') do
      session.send_string('sudo gi')
      wait_for { session.content }.to eq('sudo gimp')
    end
  end

  it 'keeps the default strategies for a word that is an argument' do
    with_history('ls git x') do
      session.send_string('ls git ')
      wait_for { session.content }.to eq('ls git x')
    end
  end

  it 'ends on a loop of aliases' do
    with_history('loop1 x') do
      session.send_string('loop1 ')
      wait_for { session.content }.to eq('loop1 x')
    end
  end

  context 'when a wrapper is a key itself' do
    let(:options) do
      ['_zsh_autosuggest_strategy_gitty() { typeset -g suggestion="${1}from gitty" }',
       'typeset -gA ZSH_AUTOSUGGEST_COMMAND_STRATEGIES=(git gitty sudo history)']
    end

    it 'uses its strategies' do
      with_history('sudo git push') do
        session.send_string('sudo git ')
        wait_for { session.content }.to eq('sudo git push')
      end
    end
  end
end

describe 'ZSH_AUTOSUGGEST_COMMAND_STRATEGIES' do
  let(:options) do
    ['_zsh_autosuggest_strategy_nothing() { }',
     'typeset -gA ZSH_AUTOSUGGEST_COMMAND_STRATEGIES=(git "nothing history")']
  end

  it 'tries the strategies set for a command in order' do
    with_history('git push', 'echo x') do
      session.send_string('git p')
      wait_for { session.content }.to eq('git push')
    end
  end

  it 'warns about an unknown name once and uses the others' do
    with_history('make test') do
      session.run_command('ZSH_AUTOSUGGEST_COMMAND_STRATEGIES[make]="nosuch history"')
      session.send_keys('C-l')
      session.send_string('make t')
      wait_for { session.content }.to eq("make test\nzsh-autosuggestions: unknown strategy: nosuch")
      session.send_keys('C-u')
      session.send_keys('C-l')
      session.send_string('make t')
      wait_for { session.content }.to eq('make test')
      sleep 0.5
      expect(session.content).to eq('make test')
    end
  end
end
