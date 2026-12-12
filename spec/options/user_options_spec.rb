# Shell options a user may have set, before or after loading the plugin.
# The plugin's own code must not depend on them.
describe 'with user shell options' do
  shared_examples 'a working plugin' do
    it 'shows and accepts a suggestion' do
      with_history('echo hello world') do
        session.send_string('echo h')
        wait_for { session.content }.to eq('echo hello world')

        session.send_keys('C-e')
        wait_for { session.cursor }.to eq([16, 0])
        expect(session.content).to eq('echo hello world')
      end
    end

    it 'partially accepts a suggestion' do
      with_history('echo hello world') do
        session.send_string('echo h')
        wait_for { session.content }.to eq('echo hello world')

        session.send_keys('M-f')
        wait_for { session.cursor }.to eq([11, 0])
        expect(session.content).to eq('echo hello world')

        session.send_keys('C-e', 'enter')
        wait_for { session.content }.to end_with("\nhello world")
      end
    end

    it 'falls back to the next strategy' do
      with_history('echo hello world') do
        session.run_command('_zsh_autosuggest_strategy_nothing() { }; ZSH_AUTOSUGGEST_STRATEGY=(nothing history)')
        session.clear_screen
        session.send_string('echo h')
        wait_for { session.content }.to eq('echo hello world')
      end
    end
  end

  %w[KSH_ARRAYS NOUNSET FORCE_FLOAT POSIX_IDENTIFIERS].each do |option|
    context "when #{option} is set before loading" do
      let(:before_sourcing) { -> { session.run_command("setopt #{option}") } }

      it_behaves_like 'a working plugin'
    end

    context "when #{option} is set after loading" do
      let(:options) { ["setopt #{option}"] }

      it_behaves_like 'a working plugin'
    end
  end
end
