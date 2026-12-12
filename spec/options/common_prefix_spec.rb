describe 'ZSH_AUTOSUGGEST_COMMON_PREFIX' do
  let(:history) { ["git checkout -b 'branch-x'", "git checkout -b 'different-y'", "git checkout -b 'another-z'", 'ls one'] }

  context 'when unset' do
    it 'suggests the newest match' do
      with_history(*history) do
        session.send_string('git c')
        wait_for { session.content }.to eq("git checkout -b 'another-z'")
      end
    end
  end

  [['unset ZSH_AUTOSUGGEST_USE_ASYNC'], []].each do |async|
    context(async.empty? ? 'when set, asynchronously' : 'when set, synchronously') do
      let(:options) { async + ['ZSH_AUTOSUGGEST_COMMON_PREFIX=1', 'bindkey "^N" autosuggest-next'] }

      it 'suggests what the recent matches share' do
        with_history(*history) do
          session.send_string('git c')
          wait_for { session.content }.to eq("git checkout -b '")
        end
      end

      it 'suggests the newest match once the shared part is typed' do
        with_history(*history) do
          session.send_string('git c')
          wait_for { session.content }.to eq("git checkout -b '")
          session.send_string("heckout -b '")
          wait_for { session.content }.to eq("git checkout -b 'another-z'")
        end
      end

      it 'accepts the shared part' do
        with_history(*history) do
          session.send_string('git c')
          wait_for { session.content }.to eq("git checkout -b '")
          session.send_keys('C-e')
          wait_for { session.cursor }.to eq([17, 0])
          wait_for { session.content }.to eq("git checkout -b 'another-z'")
        end
      end

      it 'suggests a single match whole' do
        with_history(*history) do
          session.send_string('l')
          wait_for { session.content }.to eq('ls one')
        end
      end

      it 'leaves cycling to whole matches' do
        with_history(*history) do
          session.send_string('git c')
          wait_for { session.content }.to eq("git checkout -b '")
          session.send_keys('C-n')
          wait_for { session.content }.to eq("git checkout -b 'another-z'")
        end
      end
    end
  end

  context 'set to a number' do
    let(:options) { ['ZSH_AUTOSUGGEST_COMMON_PREFIX=2'] }

    it 'compares that many matches' do
      with_history('git status', "git checkout -b 'x1'", "git checkout -b 'x2'") do
        session.send_string('git c')
        wait_for { session.content }.to eq("git checkout -b 'x")
      end
    end
  end
end
