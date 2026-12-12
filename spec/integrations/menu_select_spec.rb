require 'fileutils'
require 'tmpdir'

describe 'a suggestion around menu selection' do
  let(:dir) do
    Dir.mktmpdir.tap { |d| %w[alpha1 alpha2].each { |n| Dir.mkdir(File.join(d, n)) } }
  end

  after { FileUtils.rm_rf(dir) }

  let(:after_sourcing) do
    -> do
      session.
        run_command('autoload -Uz compinit; compinit -D; zmodload zsh/complist').
        run_command('zstyle ":completion:*" menu yes select').
        run_command("cd #{dir}")
    end
  end

  [['unset ZSH_AUTOSUGGEST_USE_ASYNC'], []].each do |async|
    context(async.empty? ? 'asynchronously' : 'synchronously') do
      let(:options) { async }

      it 'is hidden while the menu is open and back after a selection' do
        with_history('ls alpha2/ -l') do
          session.send_string('ls al')
          wait_for { session.content }.to eq('ls alpha2/ -l')
          session.send_keys('tab')
          wait_for { session.content.lines.first.to_s.rstrip }.to eq('ls alpha1/')
          session.send_keys('Right')
          wait_for { session.content.lines.first.to_s.rstrip }.to eq('ls alpha2/')
          session.send_keys('enter')
          wait_for { session.content }.to eq('ls alpha2/ -l')
          expect(session.content(esc_seqs: true)).to include("\e[90m -l")
        end
      end
    end
  end
end
