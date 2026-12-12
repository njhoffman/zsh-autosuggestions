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

# Plugin managers may source a config that sets the prefix after the plugin
# has already bound its widgets
describe 'changing ZSH_AUTOSUGGEST_ORIGINAL_WIDGET_PREFIX after the first bind' do
  let(:after_sourcing) { -> { session.run_command('ZSH_AUTOSUGGEST_ORIGINAL_WIDGET_PREFIX=my-orig') } }

  it 'keeps the wrapped widgets working' do
    with_history('echo hello') do
      session.send_string('echo h')
      wait_for { session.content }.to eq('echo hello')
      session.send_keys('C-e')
      wait_for { session.content(esc_seqs: true) }.to eq('echo hello')
    end
  end

  it 'does not wrap the originals saved under the old prefix' do
    session.run_command('print -r -- "w=$widgets[autosuggest-orig-1-self-insert]"')
    wait_for { session.content }.to end_with('w=user:_zsh_autosuggest_orig_self-insert')
  end
end
