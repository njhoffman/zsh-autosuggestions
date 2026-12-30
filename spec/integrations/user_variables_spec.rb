require 'fileutils'
require 'tmpdir'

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
