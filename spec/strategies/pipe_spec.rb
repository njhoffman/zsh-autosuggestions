describe 'the `pipe` strategy' do
  let(:history) { ['ps aux | grep -i foo | wc -l', 'ls | sort | uniq -c; echo done', "echo 'a|b' | tr a b"] }

  [['unset ZSH_AUTOSUGGEST_USE_ASYNC'], []].each do |async|
    context(async.empty? ? 'asynchronously' : 'synchronously') do
      let(:options) { async + ['ZSH_AUTOSUGGEST_STRATEGY=(history pipe)'] }

      it 'suggests the rest of a pipeline that followed the typed command' do
        with_history(*history) do
          session.send_string('cat x | gr')
          wait_for { session.content }.to eq('cat x | grep -i foo | wc -l')
        end
      end

      it 'keeps a ; or && inside quotes' do
        with_history("ls | grep 'a;b' && echo done", 'ls | awk "{print \\$2; exit}" || true') do
          session.send_string('cat x | gr')
          wait_for { session.content }.to eq("cat x | grep 'a;b'")
          session.send_keys(*['BSpace'] * 2).send_string('aw')
          wait_for { session.content }.to eq('cat x | awk "{print \\$2; exit}"')
        end
      end

      it 'starts the typed command after the last real pipe, not a | in quotes' do
        with_history('cat f | yes please') do
          session.send_string('ls | grep "x|y')
          session.sync
          sleep 0.6
          expect(session.content).to eq('ls | grep "x|y')
          session.send_string('" | y')
          wait_for { session.content }.to eq('ls | grep "x|y" | yes please')
        end
      end

      it 'suggests nothing after a ||, ; or & that follows the last pipe' do
        with_history('q | bar') do
          session.send_string('ls | grep foo || b')
          session.sync
          sleep 0.6
          expect(session.content).to eq('ls | grep foo || b')
          session.send_keys('C-u').send_string('ls | grep foo & b')
          session.sync
          sleep 0.6
          expect(session.content).to eq('ls | grep foo & b')
          session.send_keys('C-u').send_string('ls | grep foo; b')
          session.sync
          sleep 0.6
          expect(session.content).to eq('ls | grep foo; b')
        end
      end

      it 'ends a tail at a &, and takes a |&' do
        with_history('ls | grep x & echo bg', 'ls | sort |& tee log') do
          session.send_string('cat | gr')
          wait_for { session.content }.to eq('cat | grep x')
          session.send_keys('C-u').send_string('cat |& t')
          wait_for { session.content }.to eq('cat |& tee log')
        end
      end

      it 'takes a newline after the pipe as a continuation' do
        with_history('ps | wc -l') do
          session.send_string('ls |')
          session.send_keys('C-v', 'C-j')
          session.send_string('w')
          wait_for { session.content }.to end_with('wc -l')
        end
      end

      it 'stops at the end of that pipeline' do
        with_history(*history) do
          session.send_string('cat x | so')
          wait_for { session.content }.to eq('cat x | sort | uniq -c')
        end
      end

      it 'suggests the newest pipe after a bare pipe, with a space' do
        with_history(*history) do
          session.send_string('cat x |')
          wait_for { session.content }.to eq('cat x | tr a b')
        end
      end

      it 'matches after the last pipe of the buffer' do
        with_history(*history) do
          session.send_string('cat x | sort | u')
          wait_for { session.content }.to eq('cat x | sort | uniq -c')
        end
      end

      it 'leaves a buffer without a pipe to the other strategies' do
        with_history(*history) do
          session.send_string('ps')
          wait_for { session.content }.to eq('ps aux | grep -i foo | wc -l')
          session.send_keys('C-u')
          session.send_string("echo '|' w")
          session.sync
          sleep 0.3
          expect(session.content).to eq("echo '|' w")
        end
      end

      it 'suggests nothing for a command that never followed a pipe' do
        with_history(*history) do
          session.send_string('cat x | zz')
          sleep 0.3
          session.send_string('z')
          session.sync
          sleep 0.3
          expect(session.content).to eq('cat x | zzz')
          session.send_keys('BSpace', 'BSpace', 'BSpace')
          session.send_string('w')
          wait_for { session.content }.to eq('cat x | wc -l')
        end
      end
    end
  end

  context 'with ZSH_AUTOSUGGEST_HISTORY_IGNORE' do
    let(:options) { ['ZSH_AUTOSUGGEST_STRATEGY=pipe', 'ZSH_AUTOSUGGEST_HISTORY_IGNORE="ps *"'] }

    it 'skips ignored entries' do
      with_history('ls | grep old', 'ps aux | grep -i foo') do
        session.send_string('cat x | gr')
        wait_for { session.content }.to eq('cat x | grep old')
      end
    end
  end

  context 'with ZSH_AUTOSUGGEST_CASE_INSENSITIVE' do
    let(:options) { ['ZSH_AUTOSUGGEST_STRATEGY=pipe', 'ZSH_AUTOSUGGEST_CASE_INSENSITIVE=1'] }

    it 'matches in any case' do
      with_history('ps aux | grep -i foo') do
        session.send_string('cat x | GR')
        wait_for { session.content }.to eq('cat x | GRep -i foo')
        session.send_keys('C-e')
        wait_for { session.content }.to eq('cat x | grep -i foo')
      end
    end
  end

  context 'with ZSH_AUTOSUGGEST_EXISTING_COMMANDS' do
    let(:options) { ['ZSH_AUTOSUGGEST_STRATEGY=pipe', 'ZSH_AUTOSUGGEST_EXISTING_COMMANDS=1'] }

    it 'falls back past a pipeline running a command that is gone' do
      with_history('ls | grep a | sort', 'ls | grep b | zasgone') do
        session.send_string('cat x | gr')
        wait_for { session.content }.to eq('cat x | grep a | sort')
      end
    end
  end
end
