require 'tmpdir'

describe 'vi mode edge cases' do
  let(:dir) { Dir.mktmpdir }
  let(:before_sourcing) { -> { session.run_command('bindkey -v') } }
  let(:after_sourcing) do
    -> do
      FileUtils.mkdir_p(File.join(dir, 'hello'))
      FileUtils.touch(File.join(dir, 'hello', 'world'))
      FileUtils.touch(File.join(dir, 'run-test-script.sh'))
      session.run_command("cd #{dir}")
      session.run_command('autoload -Uz compinit && compinit -u -D')
    end
  end

  after { FileUtils.rm_rf(dir) }

  # Run the buffer alone (accept-line drops any suggestion) to see it
  def run_buffer
    session.send_keys('0', 'i')
    session.send_string('print -r -- ')
    session.send_keys('enter')
  end

  # Escape removes the suffix completion added; `l` right after it must not
  # accept the old suggestion text against the shorter buffer
  it 'keeps the slash a completion added before the suggestion (#830)' do
    with_history('file hello/world') do
      session.send_string('file he')
      session.send_keys('tab')
      wait_for { session.content }.to eq('file hello/world')
      session.send_keys('escape', 'l')
      wait_for { session.content }.to eq('file hello/world')
      run_buffer
      wait_for { session.content }.to end_with("\nfile hello/world")
    end
  end

  it 'keeps the space a completion added after a command (#528)' do
    with_history('./run-test-script.sh foo') do
      session.send_string('./run-t')
      session.send_keys('tab')
      wait_for { session.content }.to eq('./run-test-script.sh foo')
      session.send_keys('escape', 'l')
      wait_for { session.content }.to eq('./run-test-script.sh foo')
      run_buffer
      wait_for { session.content }.to end_with("\n./run-test-script.sh foo")
    end
  end

  it 'accepts a path with vi-forward-word without doubling it (#709)' do
    with_history('ls .local/share/evolution') do
      session.send_string('ls .l')
      wait_for { session.content }.to eq('ls .local/share/evolution')
      session.send_keys('escape', 'w')
      sleep 0.3
      expect(session.content).to eq('ls .local/share/evolution')
      run_buffer
      wait_for { session.content }.to match(%r{\nls \.local/?\z})
    end
  end
end
