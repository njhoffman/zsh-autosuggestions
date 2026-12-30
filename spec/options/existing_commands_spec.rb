describe 'ZSH_AUTOSUGGEST_EXISTING_COMMANDS' do
  context 'when unset' do
    it 'suggests a command that is gone' do
      with_history('ls x', 'zasgone x') do
        session.send_string('z')
        wait_for { session.content }.to eq('zasgone x')
      end
    end
  end

  [['unset ZSH_AUTOSUGGEST_USE_ASYNC'], []].each do |async|
    context(async.empty? ? 'when set, asynchronously' : 'when set, synchronously') do
      let(:options) do
        async + ['ZSH_AUTOSUGGEST_EXISTING_COMMANDS=1', 'zas-fn() { }', 'alias zas-al=true',
                 'bindkey "^N" autosuggest-next']
      end

      it 'falls back to an older entry whose command exists' do
        with_history('zas-fn one', 'zasgone two') do
          session.send_string('zas')
          wait_for { session.content }.to eq('zas-fn one')
        end
      end

      it 'counts aliases' do
        with_history('zas-al one', 'zasgone two') do
          session.send_string('zas')
          wait_for { session.content }.to eq('zas-al one')
        end
      end

      {
        'arithmetic' => '(( zasn = 1 )) && ls',
        'arithmetic after a command' => 'ls; (( zasn = 1 ))',
        'an anonymous function' => '() { ls }',
        'a =cmd word' => '=ls -l',
        'a job' => '%zasjob'
      }.each do |what, line|
        it "keeps a line with #{what}" do
          with_history(line) do
            session.send_string(line[0, 2])
            wait_for { session.content }.to eq(line)
          end
        end
      end

      it 'checks each command of a pipeline or list' do
        with_history('ls | cat', 'ls | zasgone', 'ls && zasgone') do
          session.send_string('ls ')
          wait_for { session.content }.to eq('ls | cat')
        end
      end

      {
        'a wrapper option that takes a value' => ['sudo -u root ls', 'sudo -u root zasgone', 'sudo -u'],
        'an array assignment' => ['zasarr=(one two)', 'zasarr=(zasgone two) zasgone', 'zasarr='],
        'a leading redirection' => ['2>/dev/null ls x', '2>/dev/null zasgone x', '2>/dev/null '],
        'a function definition' => ['zasf() { ls }', 'zasf() zasgone', 'zasf()']
      }.each do |what, (kept, gone, typed)|
        it "keeps a line past #{what}" do
          with_history(kept, gone) do
            session.send_string(typed)
            wait_for { session.content }.to eq(kept)
          end
        end
      end

      it 'looks past assignments and wrappers' do
        with_history('FOO=1 command ls', 'FOO=1 command zasgone') do
          session.send_string('FOO=1 c')
          wait_for { session.content }.to eq('FOO=1 command ls')
        end
      end

      it 'drops a hashed command whose file is gone' do
        with_history('zas-fn one', 'zashashed two') do
          session.run_command('hash zashashed=/nonexistent/zashashed')
          session.clear_screen
          session.send_string('zas')
          wait_for { session.content }.to eq('zas-fn one')
        end
      end

      it 'keeps words it cannot check' do
        with_history('$ZAS_CMD x') do
          session.send_string('$Z')
          wait_for { session.content }.to eq('$ZAS_CMD x')
        end
      end

      it 'skips them when cycling' do
        with_history('zas-fn one', 'zasgone two', 'zas-al three') do
          session.send_string('zas')
          wait_for { session.content }.to eq('zas-al three')
          session.send_keys('C-n')
          wait_for { session.content }.to eq('zas-fn one')
          session.send_keys('C-n')
          wait_for { session.content }.to eq('zas-al three')
        end
      end
    end
  end
end

describe 'ZSH_AUTOSUGGEST_EXISTING_COMMANDS with a suffix alias' do
  let(:dir) { Dir.mktmpdir('zas-salias-').tap { |d| File.write(File.join(d, 'zasnotes.txt'), "x\n") } }
  let(:options) { ['ZSH_AUTOSUGGEST_EXISTING_COMMANDS=1', 'alias -s txt=cat'] }
  let(:after_sourcing) { -> { session.run_command("cd #{dir}") } }
  after { FileUtils.rm_rf(dir) }

  it 'keeps a line that runs a file through its suffix alias' do
    with_history('zasnotes.txt', 'zasgone x') do
      session.send_string('zas')
      wait_for { session.content }.to eq('zasnotes.txt')
    end
  end
end
