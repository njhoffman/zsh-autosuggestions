require 'fileutils'
require 'tmpdir'

# Regressions found by the second 2026-12-12 review
describe 'the user\'s $REPLY' do
  it 'survives an async suggestion' do
    with_history('echo hello') do
      session.run_command('REPLY=mine')
      session.clear_screen
      session.send_string('echo h')
      wait_for { session.content }.to eq('echo hello')
      session.send_keys('C-u')
      session.run_command('print -r -- "[$REPLY]"')
      wait_for { session.content }.to end_with("\n[mine]")
    end
  end

  context 'with the command recorder' do
    let(:dir) { Dir.mktmpdir }
    let(:options) { ["HISTFILE=#{dir}/hist", "ZSH_AUTOSUGGEST_RECORDER_FILE=#{dir}/commands", 'ZSH_AUTOSUGGEST_SKIP_FAILED=1'] }

    after { FileUtils.rm_rf(dir) }

    it 'survives the recorder\'s hooks' do
      session.run_command('REPLY=mine')
      session.run_command('print -r -- "[$REPLY]"')
      wait_for { session.content }.to end_with("\n[mine]")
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

describe 'with set -x' do
  let(:log) { File.join(Dir.tmpdir, "zas-xtrace-#{Process.pid}-#{rand(1 << 30)}") }

  after { FileUtils.rm_f(log) }

  it 'traces at most a line per keystroke of the plugin' do
    with_history('echo hello') do
      session.run_command("exec 2>#{log}")
      session.run_command('set -x')
      session.clear_screen
      sleep 0.5
      File.write(log, '')
      session.send_string('echo h')
      wait_for { session.content }.to eq('echo hello')
      sleep 0.5
      expect(File.read(log).lines.count).to be <= 6
    end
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

describe 'the spec harness' do
  it 'sends single quotes as typed' do
    session.run_command("print -r -- 'it'\"'\"'s here'")
    wait_for { session.content }.to end_with("\nit's here")
  end
end

describe 'the README FAQ widget that accepts without moving the cursor' do
  let(:options) do
    ['ZSH_AUTOSUGGEST_IGNORE_WIDGETS+=(accept-keep-cursor)',
     'accept-keep-cursor() { local -i cursor=$CURSOR; CURSOR=$#BUFFER; zle autosuggest-accept; CURSOR=$cursor }',
     'zle -N accept-keep-cursor', 'bindkey "^T" accept-keep-cursor']
  end

  it 'accepts the suggestion and leaves the cursor where it was' do
    with_history('echo hello world') do
      session.send_string('echo h')
      wait_for { session.content }.to eq('echo hello world')
      session.send_keys('C-b')
      session.send_keys('C-t')
      wait_for { session.cursor }.to eq([5, 0])
      session.send_string('X')
      wait_for { session.content }.to eq('echo Xhello world')
    end
  end
end
