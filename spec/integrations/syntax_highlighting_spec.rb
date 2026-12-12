# Interop with syntax highlighters (#483, #158, #529, #673), pinned in the
# Makefile and fetched by `make deps`; skipped for one that is missing.
PLUGINS_DIR = File.expand_path('../../vendor/plugins', __dir__) unless defined?(PLUGINS_DIR)

{
  'zsh-syntax-highlighting' => 'zsh-syntax-highlighting.zsh',
  'fast-syntax-highlighting' => 'fast-syntax-highlighting.plugin.zsh'
}.each do |name, file|
  path = File.join(PLUGINS_DIR, name, file)

  describe "with #{name}", skip: (File.exist?(path) ? false : "#{path} missing (make deps)") do
    let(:term_opts) { { width: 100 } }
    # A slash ends a word, as in #483
    let(:source_highlighter) { "source #{path}; WORDCHARS=${WORDCHARS:s./.}" }

    shared_examples 'interop' do
      it 'does not duplicate a word on repeated partial accepts (#483)' do
        with_history('cd Test1/Test2') do
          session.send_string('cd')
          wait_for { session.content }.to eq('cd Test1/Test2')
          5.times { session.send_keys('M-f') }
          wait_for { session.cursor }.to eq([14, 0])
          expect(session.content).to eq('cd Test1/Test2')
        end
      end

      it 'leaves no suggestion style on accepted text (#158)' do
        with_history('ls -la Test1') do
          session.send_string('ls')
          wait_for { session.content(esc_seqs: true) }.to include("\e[90m -la Test1")
          session.send_keys('C-e')
          wait_for { session.cursor }.to eq([12, 0])
          sleep 0.3
          expect(session.content).to eq('ls -la Test1')
          expect(session.content(esc_seqs: true)).not_to include("\e[90m")
        end
      end

      it 'keeps the suggestion style on the rest after a partial accept' do
        with_history('ls -la Test1') do
          session.send_string('ls')
          wait_for { session.content }.to eq('ls -la Test1')
          session.send_keys('M-f')
          wait_for { session.content(esc_seqs: true) }.to match(/\e\[90m-la Test1/)
        end
      end
    end

    [['unset ZSH_AUTOSUGGEST_USE_ASYNC'], []].each do |async|
      mode = async.empty? ? 'asynchronously' : 'synchronously'

      context "sourced after the plugin, #{mode}" do
        let(:options) { async }
        let(:after_sourcing) { -> { session.run_command(source_highlighter) } }

        include_examples 'interop'
      end

      context "sourced before the plugin, #{mode}" do
        let(:options) { async }
        let(:before_sourcing) { -> { session.run_command(source_highlighter) } }

        include_examples 'interop'
      end
    end
  end
end
