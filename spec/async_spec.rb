require 'fileutils'
require 'tmpdir'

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

describe 'a request still running when a line is accepted' do
  let(:marker) { File.join(Dir.tmpdir, "zas-pending-#{Process.pid}-#{rand(1 << 30)}") }
  let(:options) { ["_zsh_autosuggest_strategy_slow() { sleep 2; : >| #{marker} }", 'ZSH_AUTOSUGGEST_STRATEGY=(slow)'] }

  after { FileUtils.rm_f(marker) }

  it 'is cancelled rather than left running beside the command' do
    session.send_string('true')
    session.send_keys('enter')
    sleep 3.5
    expect(File.exist?(marker)).to be(false)
  end
end

describe 'a suggestion that arrives while a widget reads keys (isearch)' do
  let(:options) do
    ['_zsh_autosuggest_strategy_slowhist() { sleep 1; _zsh_autosuggest_strategy_history "$1" }',
     'ZSH_AUTOSUGGEST_STRATEGY=(slowhist)']
  end

  it 'is not accepted onto the line isearch found' do
    with_history('ls /tmp', 'git status') do
      session.send_string('g')
      session.send_keys('C-r')
      sleep 1.5
      session.send_string('tmp')
      session.send_keys('C-e', 'C-e')
      sleep 1.5
      session.send_keys('C-a')
      session.send_string('print -r -- ')
      session.send_keys('enter')
      wait_for { session.content }.to end_with("\nls /tmp")
    end
  end
end

# README: zsh 5.9 added zle -f nolast, so an async response no longer becomes
# $LASTWIDGET; on 5.8 it does
describe '$LASTWIDGET after an async response' do
  let(:zsh_version) do
    Gem::Version.new(`#{TerminalSession::ZSH_BIN} -fc 'print -r -- ${ZSH_VERSION%%-*}'`.strip)
  end
  let(:options) do
    ['ZSH_AUTOSUGGEST_IGNORE_WIDGETS+=(show-last)', 'show-last() { zle -M "last=$LASTWIDGET" }',
     'zle -N show-last', 'bindkey "^T" show-last']
  end

  it 'is the last widget the user ran from zsh 5.9 on, the response widget before' do
    with_history('echo hello') do
      session.send_string('e')
      wait_for { session.content }.to eq('echo hello')
      sleep 0.3
      session.send_keys('C-t')
      expected = zsh_version >= Gem::Version.new('5.9') ? 'last=self-insert' : 'last=autosuggest-suggest'
      wait_for { session.content }.to eq("echo hello\n#{expected}")
    end
  end
end

# A strategy's miss cache is set in the request's child; the child sends it
# back, so the next request for a longer prefix returns at once
describe 'a miss found by an async request' do
  let(:options) do
    ['ZSH_AUTOSUGGEST_STRATEGY=(history pipe history_words)', 'ZSH_AUTOSUGGEST_IGNORE_WIDGETS+=(show-miss)',
     'show-miss() { zle -M "pipe=$_ZSH_AUTOSUGGEST_PIPE_MISS_PREFIX words=$_ZSH_AUTOSUGGEST_HISTORY_WORDS_MISS_PREFIX" }', 'zle -N show-miss', 'bindkey "^T" show-miss']
  end

  it 'is kept by the shell for the next request' do
    with_history('ls | grep foo') do
      session.send_string('ls | zqx')
      # Not a key on every poll: zle runs the response handler only once no
      # key is waiting
      wait(5).for { sleep 0.3; session.send_keys('C-t').content }.to eq("ls | zqx\npipe=zqx words=zqx")
    end
  end
end

# A cancel signals the child's process group when it leads one (zsh up to
# 5.9 with MONITOR); otherwise the child stops what it started itself
describe 'a cancelled request whose strategy runs a command' do
  # A sleep of its own, so specs running elsewhere on the machine don't count
  let(:seconds) { "9.#{rand(10_000..99_999)}" }
  let(:options) do
    ['unsetopt monitor', "_zsh_autosuggest_strategy_slow() { command sleep #{seconds}; typeset -g suggestion= }",
     'ZSH_AUTOSUGGEST_STRATEGY=(slow)']
  end

  # The pids of our sleeps still running (not zombies)
  def sleeper_pids
    `ps -A -o pid= -o stat= -o args=`.lines.filter_map do |l|
      l[/\A\s*(\d+)\s+[^Z]\S*\s+sleep #{Regexp.escape(seconds)}$/, 1]
    end
  end

  def sleepers
    sleeper_pids.size
  end

  after { system('pkill', '-f', "^sleep #{Regexp.escape(seconds)}$") }

  shared_examples 'stopping its command' do
    it 'leaves no process running' do
      session.send_string('a')
      wait_for { sleepers }.to eq(1)
      first = sleeper_pids
      # The next key cancels the first request, whose sleep is replaced
      session.send_string('b')
      wait_for { sleeper_pids }.not_to eq(first)
      expect(sleepers).to eq(1)
      session.send_keys('C-u')
      wait_for { sleepers }.to eq(0)
    end
  end

  include_examples 'stopping its command'

  # Up to zsh 5.9 the request then has a process group of its own, which a
  # cancel signals; later zsh signals the request, as without job control
  context 'with job control' do
    let(:options) { super().reject { |o| o == 'unsetopt monitor' } }

    include_examples 'stopping its command'
  end

  # Minimal containers have no ps: the processes are found in /proc
  context 'without ps', if: File.exist?('/proc/self/stat') do
    let(:bin) do
      Dir.mktmpdir.tap { |d| File.symlink(`sh -c 'command -v sleep'`.strip, File.join(d, 'sleep')) }
    end
    let(:options) { super() + ["path=(#{bin})"] }

    after { FileUtils.rm_rf(bin) }

    it 'leaves no process running' do
      session.send_string('a')
      wait_for { sleepers }.to eq(1)
      session.send_keys('C-u')
      wait_for { sleepers }.to eq(0)
    end
  end
end

# The child's stdout is the response pipe
describe 'an async request' do
  context 'with a strategy that prints' do
    let(:options) do
      ['_zsh_autosuggest_strategy_noisy() { print noise; print more; typeset -g suggestion="echo noisy-ok" }',
       'ZSH_AUTOSUGGEST_STRATEGY=(noisy)']
    end

    it 'still shows its suggestion' do
      session.send_string('echo n')
      wait_for { session.content }.to eq('echo noisy-ok')
    end
  end

  context 'with a strategy that starts a background job' do
    let(:options) do
      ['_zsh_autosuggest_strategy_bg() { command sleep 3 &! typeset -g suggestion="echo bg-ok" }',
       'ZSH_AUTOSUGGEST_STRATEGY=(bg)']
    end

    it 'shows its suggestion without waiting for the job' do
      session.send_string('echo b')
      wait(1.5).for { session.content }.to eq('echo bg-ok')
    end
  end
end
