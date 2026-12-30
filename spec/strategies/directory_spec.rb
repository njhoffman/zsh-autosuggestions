require 'fileutils'
require 'tmpdir'

describe 'the command recorder' do
  let(:dir) do
    Dir.mktmpdir.tap { |d| %w[a b a/sub].each { |n| FileUtils.mkdir_p(File.join(d, n)) } }
  end
  let(:records) { File.join(dir, 'state', 'commands') }

  after { FileUtils.rm_rf(dir) }

  let(:recording) { ["HISTFILE=#{dir}/hist", "ZSH_AUTOSUGGEST_RECORDER_FILE=#{records}"] }

  def run_and_wait(*commands)
    commands.each { |c| session.run_command(c) }
    session.run_command('print -r -- done-marker')
    wait_for { session.content }.to include("\ndone-marker")
    session.clear_screen
  end

  describe 'the directory strategy' do
    let(:options) { recording + ['ZSH_AUTOSUGGEST_STRATEGY=(directory)'] }

    before do
      run_and_wait("cd #{dir}/a", 'echo in-a', 'cd ../b', 'echo in-b', 'cd ../a/sub', 'echo in-sub', 'cd ..')
    end

    it 'suggests what was run in this directory before what was run below it' do
      session.send_string('echo i')
      wait_for { session.content }.to eq('echo in-a')
    end

    it 'suggests what was run in another directory there' do
      run_and_wait('cd ../b')
      session.send_string('echo i')
      wait_for { session.content }.to eq('echo in-b')
    end

    it 'falls back to directories below this one' do
      run_and_wait('cd ..')
      session.send_string('echo i')
      wait_for { session.content }.to eq('echo in-sub')
    end

    it 'records the status and directory of each command' do
      lines = File.readlines(records, chomp: true)
      expect(lines).to include("0\t#{dir}/a\techo in-a", "0\t#{dir}/a/sub\techo in-sub")
    end

    it 'reads commands another shell recorded' do
      File.open(records, 'a') { |f| f.puts("0\t#{dir}/a\techo from-elsewhere") }
      run_and_wait('true')
      session.send_string('echo f')
      wait_for { session.content }.to eq('echo from-elsewhere')
    end

    context 'with ZSH_AUTOSUGGEST_HISTORY_IGNORE' do
      let(:options) { recording + ['ZSH_AUTOSUGGEST_STRATEGY=(directory)', 'ZSH_AUTOSUGGEST_HISTORY_IGNORE="echo in-a"'] }

      it 'skips matching commands, here and below' do
        session.send_string('echo i')
        wait_for { session.content }.to eq('echo in-sub')
      end
    end

    context 'with ZSH_AUTOSUGGEST_CASE_INSENSITIVE' do
      let(:options) { recording + ['ZSH_AUTOSUGGEST_STRATEGY=(directory)', 'ZSH_AUTOSUGGEST_CASE_INSENSITIVE=1'] }

      it 'matches the prefix in any case' do
        session.send_string('ECHO I')
        wait_for { session.content }.to eq('ECHO In-a')
      end
    end
  end

  describe 'ZSH_AUTOSUGGEST_SKIP_FAILED' do
    before do
      run_and_wait('echo good', 'echo bad; false')
    end

    context 'when set' do
      let(:options) { recording + ['ZSH_AUTOSUGGEST_SKIP_FAILED=1'] }

      it 'skips a command whose last run failed' do
        session.send_string('echo ')
        wait_for { session.content }.to eq('echo good')
      end
    end

    context 'when set, and the same command later succeeded' do
      let(:options) { recording + ['ZSH_AUTOSUGGEST_SKIP_FAILED=1'] }

      it 'suggests it again' do
        flag = File.join(dir, 'flag')
        run_and_wait("test -e #{flag}")
        FileUtils.touch(flag)
        run_and_wait("test -e #{flag}", 'echo filler')
        session.send_string('test')
        wait_for { session.content }.to eq("test -e #{flag}")
      end
    end

    context 'when set, with other precmd hooks that change $?' do
      let(:options) { recording + ['ZSH_AUTOSUGGEST_SKIP_FAILED=1', 'precmd() { false }', 'precmd_functions+=(false)'] }

      it 'records the command status' do
        run_and_wait('echo status-check')
        expect(File.readlines(records, chomp: true).grep(/echo status-check/).first).to start_with("0\t")
      end
    end

    context 'when unset' do
      let(:options) { recording }

      it 'suggests it, and records nothing' do
        session.send_string('echo ')
        wait_for { session.content }.to eq('echo bad; false')
        expect(File.exist?(records)).to be(false)
      end
    end
  end

  context 'without a history file' do
    let(:options) { ["ZSH_AUTOSUGGEST_RECORDER_FILE=#{records}", 'ZSH_AUTOSUGGEST_SKIP_FAILED=1'] }

    it 'records nothing' do
      run_and_wait('echo one')
      expect(File.exist?(records)).to be(false)
    end
  end

  context 'with a command that starts with a space' do
    let(:options) { recording + ['ZSH_AUTOSUGGEST_SKIP_FAILED=1'] }

    it 'records nothing for it' do
      run_and_wait(' echo hidden', 'echo shown')
      expect(File.read(records)).not_to include('hidden')
      expect(File.read(records)).to include("\techo shown")
    end
  end

  # zsh decides whether to keep a line after preexec: the recorder writes a
  # command once the next one shows history kept it
  context 'in sync mode' do
    let(:options) { recording + ['unset ZSH_AUTOSUGGEST_USE_ASYNC', 'ZSH_AUTOSUGGEST_STRATEGY=(directory)'] }

    it "leaves the user's REPLY as it was" do
      run_and_wait("cd #{dir}/a", 'echo in-a')
      session.run_command('REPLY=mine').clear_screen
      session.send_string('echo i')
      wait_for { session.content }.to eq('echo in-a')
      session.send_keys('C-u')
      session.run_command('print -r -- "R=$REPLY"')
      wait_for { session.content }.to end_with('R=mine')
    end
  end

  context 'with commands history does not keep' do
    let(:options) do
      recording + ['ZSH_AUTOSUGGEST_STRATEGY=(directory)', 'zshaddhistory() { [[ $1 != *secret* ]] }',
                   "HISTORY_IGNORE='*hidden*'", 'setopt hist_no_store hist_ignore_dups']
    end

    it 'records none of them' do
      run_and_wait("cd #{dir}/a", 'echo mysecret-token', 'echo hidden-thing', 'fc -l -1', 'echo dup', 'echo dup',
                   'echo after')
      text = File.read(records)
      expect(text).not_to include('secret')
      expect(text).not_to include('hidden')
      expect(text).not_to include('fc -l')
      expect(text.scan("\techo dup\n").size).to eq(1)
      expect(text).to include("\techo after\n")
      session.send_string('echo my')
      session.sync
      sleep 0.3
      expect(session.content).to eq('echo my')
    end
  end

  context 'with the command that just ran' do
    let(:options) { recording + ['ZSH_AUTOSUGGEST_STRATEGY=(directory)', 'ZSH_AUTOSUGGEST_SKIP_FAILED=1'] }

    it 'suggests it, and knows its status, before it is written' do
      run_and_wait("cd #{dir}/a", 'echo fresh-ok')
      session.run_command('echo fresh-bad; false')
      wait_for { session.content }.to include("\nfresh-bad")
      session.clear_screen
      session.send_string('echo fresh')
      wait_for { session.content }.to eq('echo fresh-ok')
      expect(File.read(records)).not_to include('fresh-bad')
    end
  end

  context 'with another shell writing to the file' do
    let(:options) { recording + ['ZSH_AUTOSUGGEST_STRATEGY=(directory)', 'ZSH_AUTOSUGGEST_SKIP_FAILED=1'] }

    it 'reads its commands and their statuses at the next prompt' do
      run_and_wait("cd #{dir}/a", 'echo mine')
      File.open(records, 'a') do |f|
        f.write("0\t#{dir}/a\techo from-other\n")
        f.write("1\t#{dir}/b\techo mine\n")
      end
      run_and_wait('true')
      session.send_string('echo f')
      wait_for { session.content }.to eq('echo from-other')
      session.send_keys('C-u')
      session.send_string('echo m')
      sleep 1
      expect(session.content).to eq('echo m')
    end
  end

  context 'with another shell replacing the file (a trim)' do
    let(:options) { recording + ['ZSH_AUTOSUGGEST_STRATEGY=(directory)'] }

    it 'reads the new file at the next prompt' do
      run_and_wait("cd #{dir}/a", 'echo mine')
      File.write("#{records}.new", "0\t#{dir}/a\techo replaced\n")
      File.rename("#{records}.new", records)
      run_and_wait('true')
      session.send_string('echo r')
      wait_for { session.content }.to eq('echo replaced')
      session.send_keys('C-u')
      session.send_string('echo m')
      session.sync
      sleep 0.3
      expect(session.content).to eq('echo m')
    end
  end

  context 'with ZSH_AUTOSUGGEST_RECORDER_SIZE' do
    let(:options) { recording + ['ZSH_AUTOSUGGEST_STRATEGY=(directory)', 'ZSH_AUTOSUGGEST_RECORDER_SIZE=3'] }

    it 'trims the file to the newest commands once it holds twice as many' do
      run_and_wait("cd #{dir}/a", *(1..6).map { |i| "echo n#{i}" })
      lines = File.readlines(records)
      expect(lines.size).to be_between(3, 6)
      # The marker itself is held until the next command (see the recorder)
      expect(lines.last).to end_with("\techo n6\n")
      expect(lines.join).not_to include('echo n1')
      session.send_string('echo n')
      wait_for { session.content }.to eq('echo n6')
    end
  end
end
