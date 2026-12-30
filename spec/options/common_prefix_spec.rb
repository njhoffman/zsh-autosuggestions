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
      let(:options) do
        async + ['ZSH_AUTOSUGGEST_COMMON_PREFIX=1', 'bindkey "^N" autosuggest-next', 'bindkey "^X" autosuggest-execute']
      end

      it 'only accepts the shared part on autosuggest-execute' do
        with_history(*history) do
          session.send_string('git c')
          wait_for { session.content }.to eq("git checkout -b '")
          session.send_keys('C-x')
          wait_for { session.cursor }.to eq([17, 0])
          wait_for { session.content }.to eq("git checkout -b 'another-z'")
        end
      end

      it 'runs a whole match on autosuggest-execute' do
        with_history('echo one two', 'echo one two') do
          session.send_string('echo o')
          wait_for { session.content }.to eq('echo one two')
          session.send_keys('C-x')
          wait_for { session.content }.to eq("echo one two\none two")
        end
      end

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

      it 'suggests the newest match after a partial accept of the whole shared part' do
        with_history(*history) do
          session.send_string('git c')
          wait_for { session.content }.to eq("git checkout -b '")
          session.send_keys('M-f', 'M-f')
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

# Each match passes the existence checks; what they share names a partial
# path or command, which the checks rejected, leaving no suggestion
describe 'ZSH_AUTOSUGGEST_COMMON_PREFIX with the existence checks' do
  let(:dir) { Dir.mktmpdir('zas-common-') }
  let(:after_sourcing) do
    lambda do
      %w[file1.txt file2.txt].each { |f| File.write(File.join(dir, f), '') }
      %w[zastool-a zastool-b].each do |f|
        File.write(File.join(dir, f), "#!/bin/sh\n")
        File.chmod(0o755, File.join(dir, f))
      end
      session.run_command("cd #{dir} && path=(#{dir} $path)")
    end
  end
  after { FileUtils.rm_rf(dir) }

  [['unset ZSH_AUTOSUGGEST_USE_ASYNC'], []].each do |async|
    context(async.empty? ? 'asynchronously' : 'synchronously') do
      context 'with ZSH_AUTOSUGGEST_EXISTING_PATHS' do
        let(:options) { async + ['ZSH_AUTOSUGGEST_COMMON_PREFIX=1', 'ZSH_AUTOSUGGEST_EXISTING_PATHS=1'] }

        it 'suggests the shared part of the paths that exist' do
          with_history('cat ./file1.txt', 'cat ./gone.txt', 'cat ./file2.txt') do
            session.send_string('cat ')
            wait_for { session.content }.to eq('cat ./file')
          end
        end
      end

      context 'with ZSH_AUTOSUGGEST_EXISTING_COMMANDS' do
        let(:options) { async + ['ZSH_AUTOSUGGEST_COMMON_PREFIX=1', 'ZSH_AUTOSUGGEST_EXISTING_COMMANDS=1'] }

        it 'suggests the shared part of the commands that exist' do
          with_history('zastool-a x', 'zastool-gone y', 'zastool-b y') do
            session.send_string('zas')
            wait_for { session.content }.to eq('zastool-')
          end
        end
      end
    end
  end
end
