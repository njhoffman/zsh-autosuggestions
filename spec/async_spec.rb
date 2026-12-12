context 'with asynchronous suggestions enabled' do
  let(:options) { ["ZSH_AUTOSUGGEST_USE_ASYNC="] }

  describe '`up-line-or-beginning-search`' do
    let(:before_sourcing) do
      -> do
        session.
          run_command('autoload -U up-line-or-beginning-search').
          run_command('zle -N up-line-or-beginning-search').
          send_string('bindkey "').
          send_keys('C-v').send_keys('up').
          send_string('" up-line-or-beginning-search').
          send_keys('enter')
      end
    end

    it 'should show previous history entries' do
      with_history(
        'echo foo',
        'echo bar',
        'echo baz'
      ) do
        session.clear_screen
        3.times { session.send_keys('up') }
        wait_for { session.content }.to eq("echo foo")
      end
    end
  end

  describe '`copy-earlier-word`' do
    let(:before_sourcing) do
      -> do
        session.
          run_command('autoload -Uz copy-earlier-word').
          run_command('zle -N copy-earlier-word').
          run_command('bindkey "^N" copy-earlier-word')
      end
    end

    it 'should cycle through previous words in the buffer' do
      session.clear_screen
      session.send_string('foo bar baz')
      sleep 0.5
      session.send_keys('C-n')
      wait_for { session.content }.to eq('foo bar bazbaz')
      session.send_keys('C-n')
      wait_for { session.content }.to eq('foo bar bazbar')
      session.send_keys('C-n')
      wait_for { session.content }.to eq('foo bar bazfoo')
    end
  end

  describe 'pressing ^C after fetching a suggestion' do
    it 'terminates the prompt and begins a new one' do
      session.send_keys('e')
      sleep 0.5
      session.send_keys('C-c')
      sleep 0.5
      session.send_keys('echo')

      wait_for { session.content }.to eq("e\necho")
    end
  end

  describe 'when `echo` is redefined after sourcing' do
    let(:after_sourcing) do
      -> { session.run_command('echo() { builtin echo broken }') }
    end

    it 'still shows the suggestion' do
      with_history('ls foo') do
        session.send_string('ls f')
        wait_for { session.content }.to eq('ls foo')
      end
    end
  end

  describe 'a suggestion that starts with a dash' do
    it 'is shown as is' do
      with_history('-n foo') do
        session.send_string('-n')
        wait_for { session.content }.to eq('-n foo')
      end
    end
  end
end
