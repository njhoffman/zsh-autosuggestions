describe 'ZSH_AUTOSUGGEST_EXISTING_PATHS' do
  let(:history) { ['cd /tmp', 'cat /tmp/zas-no-such-dir/file', 'echo a/b'] }

  context 'when unset' do
    it 'suggests a command naming a missing path' do
      with_history(*history) do
        session.send_string('cat ')
        wait_for { session.content }.to eq('cat /tmp/zas-no-such-dir/file')
      end
    end
  end

  %w[history match_prev_cmd].each do |strategy|
    context "when set, with the #{strategy} strategy" do
      let(:options) { ['ZSH_AUTOSUGGEST_EXISTING_PATHS=1', "ZSH_AUTOSUGGEST_STRATEGY=#{strategy}"] }

      it 'skips a command whose last word is a missing path' do
        with_history('cat /etc/hostname', *history) do
          session.send_string('cat ')
          wait_for { session.content }.to eq('cat /etc/hostname')
        end
      end

      it 'suggests nothing when no match names an existing path' do
        with_history('cd /zas-gone', 'cd ~/zas-gone-too') do
          session.send_string('cd ')
          sleep 1
          expect(session.content).to eq('cd')
        end
      end

      it 'keeps a cd to an existing directory' do
        with_history('cd /tmp', 'cd /zas-gone') do
          session.send_string('cd ')
          wait_for { session.content }.to eq('cd /tmp')
        end
      end

      it 'keeps words it cannot check or that are not paths' do
        with_history('cd /zas-gone', 'cd -') do
          session.send_string('cd ')
          wait_for { session.content }.to eq('cd -')
        end
        with_history('git checkout zas-no-dir/main') do
          session.send_string('git ')
          wait_for { session.content }.to eq('git checkout zas-no-dir/main')
        end
      end

      it 'keeps brace expansions and git ranges' do
        with_history('mkdir -p /tmp/zas-gone/{a,b}') do
          session.send_string('mkdir ')
          wait_for { session.content }.to eq('mkdir -p /tmp/zas-gone/{a,b}')
        end
        with_history('git log ..origin/main') do
          session.send_string('git ')
          wait_for { session.content }.to eq('git log ..origin/main')
        end
      end

      it 'checks the word before trailing redirections' do
        with_history('cat /etc/hostname', 'cat /zas-gone/file 2>/dev/null') do
          session.send_string('cat ')
          wait_for { session.content }.to eq('cat /etc/hostname')
        end
        with_history('echo x > /tmp/zas-gone-out') do
          session.send_string('echo ')
          wait_for { session.content }.to eq('echo x > /tmp/zas-gone-out')
        end
      end

      it 'checks the last command of a list' do
        with_history('cd /tmp && ls') do
          session.send_string('cd ')
          wait_for { session.content }.to eq('cd /tmp && ls')
        end
      end

      it 'keeps commands whose last word is not a path' do
        with_history('echo hello') do
          session.send_string('echo ')
          wait_for { session.content }.to eq('echo hello')
        end
      end
    end
  end
end

describe 'ZSH_AUTOSUGGEST_EXISTING_PATHS in sync mode (the history miss cache)' do
  let(:path) { "/tmp/zas-miss-cache-#{Process.pid}-#{rand(1 << 30)}" }
  let(:options) { ['unset ZSH_AUTOSUGGEST_USE_ASYNC', 'ZSH_AUTOSUGGEST_EXISTING_PATHS=1'] }

  after { FileUtils.rm_f(path) }

  it 'suggests a command once its path exists, though the history is the same' do
    with_history("cat #{path}") do
      session.send_string('cat')
      sleep 0.5
      expect(session.content).to eq('cat')
      session.send_string(' ')
      sleep 0.5
      expect(session.content).to eq('cat')
      File.write(path, '')
      session.send_string('/')
      wait_for { session.content }.to eq("cat #{path}")
    end
  end
end

describe 'ZSH_AUTOSUGGEST_EXISTING_PATHS with other strategies' do
  context 'when a custom strategy names a missing path' do
    let(:options) do
      ['ZSH_AUTOSUGGEST_EXISTING_PATHS=1',
       '_zsh_autosuggest_strategy_gone() { typeset -g suggestion="${1}/zas-gone/x" }',
       'ZSH_AUTOSUGGEST_STRATEGY=(gone history)']
    end

    it 'gives way to the next strategy' do
      with_history('cat /etc/hostname') do
        session.send_string('cat ')
        wait_for { session.content }.to eq('cat /etc/hostname')
      end
    end
  end

  context 'with ~ paths' do
    let(:options) { ['ZSH_AUTOSUGGEST_EXISTING_PATHS=1'] }

    it 'expands ~ and ~/ before checking' do
      with_history('ls ~', 'ls ~/zas-gone-dir') do
        session.send_string('ls ')
        wait_for { session.content }.to eq('ls ~')
      end
    end
  end
end

describe 'ZSH_AUTOSUGGEST_EXISTING_PATHS with cd and CDPATH' do
  let(:dir) { Dir.mktmpdir('zas-cdpath-').tap { |d| FileUtils.mkdir_p(File.join(d, 'base', 'zassub')) } }
  let(:options) { ['ZSH_AUTOSUGGEST_EXISTING_PATHS=1', "cdpath=(#{dir}/base)"] }
  after { FileUtils.rm_rf(dir) }

  it 'keeps a cd to a directory found through CDPATH' do
    with_history('cd zassub', 'cd zasgone') do
      session.send_string('cd ')
      wait_for { session.content }.to eq('cd zassub')
    end
  end
end
