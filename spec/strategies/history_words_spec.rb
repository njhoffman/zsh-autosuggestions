require 'fileutils'
require 'tmpdir'

describe 'the `history_words` strategy' do
  let(:history) { ['scp f prod-db-01.example.com:/tmp', 'echo "two words" prod-web', 'ls'] }

  [['unset ZSH_AUTOSUGGEST_USE_ASYNC'], []].each do |async|
    context(async.empty? ? 'asynchronously' : 'synchronously') do
      let(:options) { async + ['ZSH_AUTOSUGGEST_STRATEGY=(history history_words)'] }

      it 'completes the word being typed from a word of another command' do
        with_history(*history) do
          session.send_string('ssh prod-d')
          wait_for { session.content }.to eq('ssh prod-db-01.example.com:/tmp')
        end
      end

      it 'takes the newest such word' do
        with_history(*history) do
          session.send_string('ssh pro')
          wait_for { session.content }.to eq('ssh prod-web')
        end
      end

      it 'keeps a quoted word whole' do
        with_history(*history) do
          session.send_string('cat "tw')
          wait_for { session.content }.to eq('cat "two words"')
        end
      end

      it 'leaves a whole line to the history strategy before it' do
        with_history(*history) do
          session.send_string('scp f p')
          wait_for { session.content }.to eq('scp f prod-db-01.example.com:/tmp')
        end
      end

      it 'suggests nothing after a blank or for a word no line holds' do
        with_history(*history) do
          session.send_string('ssh ')
          session.sync
          sleep 0.3
          expect(session.content).to eq('ssh')
          session.send_string('zqx')
          session.sync
          sleep 0.3
          expect(session.content).to eq('ssh zqx')
        end
      end
    end
  end

  context 'with ZSH_AUTOSUGGEST_CASE_INSENSITIVE' do
    let(:options) { ['ZSH_AUTOSUGGEST_STRATEGY=history_words', 'ZSH_AUTOSUGGEST_CASE_INSENSITIVE=1'] }

    it 'matches the word in any case' do
      with_history('cp a /tmp/MixedCase.txt') do
        session.send_string('cat /tmp/mix')
        wait_for { session.content }.to eq('cat /tmp/mixedCase.txt')
      end
    end
  end

  context 'with the text only inside a quoted word' do
    let(:options) do
      ['unset ZSH_AUTOSUGGEST_USE_ASYNC', 'ZSH_AUTOSUGGEST_STRATEGY=history_words',
       'ZSH_AUTOSUGGEST_IGNORE_WIDGETS+=(show-miss)', 'show-miss() { zle -M "miss=$_ZSH_AUTOSUGGEST_HISTORY_WORDS_MISS_PREFIX" }',
       'zle -N show-miss', 'bindkey "^T" show-miss']
    end

    it 'suggests nothing, and caches the miss for the longer word' do
      with_history("git commit -m 'fix foobar'") do
        # The last key alone: the fetch is skipped while keys are pending. The
        # miss of a shorter prefix, cached by an earlier key, covers foo too.
        session.send_string('grep fo').sync
        sleep 0.3
        session.send_string('o')
        wait(5).for { sleep 0.3; session.send_keys('C-t').content }.to match(/\Agrep foo\nmiss=fo?o?\z/)
      end
    end
  end

  context 'with ZSH_AUTOSUGGEST_HISTORY_IGNORE' do
    let(:options) { ['ZSH_AUTOSUGGEST_STRATEGY=history_words', "ZSH_AUTOSUGGEST_HISTORY_IGNORE='*HUNTER2*'"] }

    it 'takes no word from an ignored line' do
      with_history('echo -pOLDvalue', 'mysql -pHUNTER2secret db') do
        session.send_string('echo -p')
        wait_for { session.content }.to eq('echo -pOLDvalue')
      end
    end
  end

  context 'with ZSH_AUTOSUGGEST_EXISTING_PATHS' do
    let(:options) { ['ZSH_AUTOSUGGEST_STRATEGY=history_words', 'ZSH_AUTOSUGGEST_EXISTING_PATHS=1'] }

    it 'skips a word naming a path that is gone' do
      with_history('cat /etc/hostname', 'cat /etc/hzasgone') do
        session.send_string('less /etc/h')
        wait_for { session.content }.to eq('less /etc/hostname')
      end
    end
  end

  context 'in ZSH_AUTOSUGGEST_COMMAND_STRATEGIES' do
    let(:options) do
      ['ZSH_AUTOSUGGEST_STRATEGY=(history)', 'typeset -gA ZSH_AUTOSUGGEST_COMMAND_STRATEGIES=(ssh "history history_words")']
    end

    it 'applies to that command only' do
      with_history(*history) do
        session.send_string('ssh prod-d')
        wait_for { session.content }.to eq('ssh prod-db-01.example.com:/tmp')
        session.send_keys('C-u').send_string('ping prod-d')
        session.sync
        sleep 0.3
        expect(session.content).to eq('ping prod-d')
      end
    end
  end

  context 'with the word only past the 128 newest lines' do
    let(:options) { ['ZSH_AUTOSUGGEST_STRATEGY=history_words'] }

    it 'finds it further back' do
      with_history('scp f old-host-07:/srv', *Array.new(200) { |n| "echo filler #{n}" }, size: 400) do
        session.send_string('ssh old-h')
        wait_for { session.content }.to eq('ssh old-host-07:/srv')
      end
    end
  end

  context 'with ZSH_AUTOSUGGEST_SKIP_FAILED' do
    let(:dir) { Dir.mktmpdir }
    let(:options) do
      ["HISTFILE=#{dir}/hist", "ZSH_AUTOSUGGEST_RECORDER_FILE=#{dir}/commands", 'ZSH_AUTOSUGGEST_SKIP_FAILED=1',
       'ZSH_AUTOSUGGEST_STRATEGY=history_words']
    end

    after { FileUtils.rm_rf(dir) }

    it 'skips a word whose line with it failed last time' do
      session.run_command(': zasw-good').run_command('ls zasw-bad').clear_screen
      session.send_string('ls zasw-')
      wait_for { session.content }.to eq('ls zasw-good')
    end
  end
end
