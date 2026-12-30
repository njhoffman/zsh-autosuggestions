require 'fileutils'
require 'tmpdir'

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
