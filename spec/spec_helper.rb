# pry for debugging a spec (binding.pry): run with PRY=1
require 'pry' if ENV['PRY']
require 'rspec/wait'
require 'terminal_session'
require 'tempfile'
require 'tmpdir'
require 'securerandom'

RSpec.shared_context 'terminal session' do
  let(:term_opts) { {} }
  let(:session) { TerminalSession.new(term_opts) }
  let(:before_sourcing) { -> {} }
  let(:after_sourcing) { -> {} }
  let(:options) { [] }
  # Set to true in a spec that expects sourcing (or its options) to print
  let(:allow_load_output) { false }

  around do |example|
    # What sourcing the plugin and setting the options print to stderr goes
    # to a file, since clear_screen would hide it: a load that prints fails
    load_errors = File.join(Dir.tmpdir, "zas-load-#{SecureRandom.hex(6)}")
    begin
      before_sourcing.call
      session.run_command("{ #{[TerminalSession::SENTINEL_SETUP, 'source zsh-autosuggestions.zsh', *options].join('; ')}; } 2>#{load_errors}; : >| #{load_errors}.done")
      i = 0
      until File.exist?("#{load_errors}.done")
        raise 'loading the plugin did not finish within 10 s' if i > 100

        sleep(0.1)
        i += 1
      end
      after_sourcing.call
      session.clear_screen
      unless allow_load_output
        output = File.exist?(load_errors) ? File.read(load_errors) : ''
        raise "loading the plugin printed:\n#{output}" unless output.empty?
      end

      example.run
    ensure
      session.destroy
      File.delete(load_errors) if File.exist?(load_errors)
      File.delete("#{load_errors}.done") if File.exist?("#{load_errors}.done")
    end
  end

  # size: the history size to keep (zsh -f keeps 30), for specs of the code
  # past the 128 newest entries
  def with_history(*commands, size: nil, &block)
    Tempfile.create do |f|
      f.write(commands.map{|c| c.gsub("\n", "\\\n")}.join("\n"))
      f.flush

      session.run_command(size ? "fc -p /dev/null #{size} 0" : 'fc -p')
      session.run_command("fc -R #{f.path}")

      session.clear_screen

      yield block

      session.send_keys('C-c')
      session.run_command('fc -P')
    end
  end
end

# The skip reason for an interop spec whose plugin (vendor/plugins, fetched by
# `make deps`) is missing, or false when it is there. With REQUIRE_PLUGINS set
# (CI) it never skips: tag the group `plugin: PATH` and its examples fail
# instead, so the specs can't pass by skipping (and the rest still run).
def plugin_missing(path)
  return false if File.exist?(path) || ENV['REQUIRE_PLUGINS']

  "#{path} missing (make deps)"
end

# Skip an example for a missing tool, or fail it with REQUIRE_PLUGINS set
def require_tool(name)
  return if system("command -v #{name} >/dev/null 2>&1")
  raise "#{name} is not installed" if ENV['REQUIRE_PLUGINS']

  skip "#{name} is not installed"
end

RSpec.configure do |config|
  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.wait_timeout = 2

  config.include_context 'terminal session'

  config.before(:each) do |example|
    path = example.metadata[:plugin]
    raise "#{path} missing: make deps could not fetch it" if path && !File.exist?(path)
  end
end
