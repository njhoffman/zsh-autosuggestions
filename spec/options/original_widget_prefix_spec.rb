describe 'an original zle widget' do
  let(:prefix) { 'autosuggest-orig-' }
  let(:after_sourcing) { -> { session.run_command("bindkey ^B #{prefix}1-backward-delete-char") } }

  shared_examples 'reachable' do
    it 'runs when invoked by its name' do
      session.send_string('echo hi')
      session.send_keys('C-b')
      wait_for { session.content }.to eq('echo h')
    end
  end

  context 'with the default prefix' do
    it_behaves_like 'reachable'
  end

  context 'when ZSH_AUTOSUGGEST_ORIGINAL_WIDGET_PREFIX is set' do
    let(:prefix) { 'my-orig-' }
    let(:options) { ["ZSH_AUTOSUGGEST_ORIGINAL_WIDGET_PREFIX=#{prefix}"] }

    it_behaves_like 'reachable'
  end
end
