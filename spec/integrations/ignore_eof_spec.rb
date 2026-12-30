# zsh warns about ^D on an empty line with IGNORE_EOF only when a builtin or
# completion widget is bound to it; the plugin's wrappers are user widgets
# (#139)
describe 'Ctrl-D on an empty line with IGNORE_EOF' do
  shared_examples 'warning' do
    it 'warns instead of listing completions' do
      session.send_keys('C-d')
      wait_for { session.content }.to eq("zsh: use 'exit' to exit.")
    end

    it 'still deletes a character inside the line' do
      session.send_string('echo ab').send_keys('Left')
      wait_for { session.cursor }.to eq([6, 0])
      session.send_keys('C-d')
      wait_for { session.content }.to eq('echo a')
    end
  end

  context 'in the emacs keymap' do
    let(:options) { ['setopt IGNORE_EOF'] }

    it_behaves_like 'warning'
  end

  context 'with compinit' do
    let(:options) { ['setopt IGNORE_EOF', 'autoload -Uz compinit', 'compinit -D -u'] }

    it_behaves_like 'warning'
  end

  context 'in the vi insert keymap' do
    let(:options) { ['setopt IGNORE_EOF', 'bindkey -v'] }

    it 'warns instead of listing completions' do
      session.send_keys('C-d')
      wait_for { session.content }.to eq("zsh: use 'exit' to exit.")
    end
  end

  context 'without IGNORE_EOF set, with a suggestion for the empty line' do
    let(:options) { ['ZSH_AUTOSUGGEST_EMPTY_BUFFER='] }

    it 'leaves other keys alone' do
      with_history('echo hello') do
        wait_for { session.content }.to eq('echo hello')
        session.send_string('e')
        wait_for { session.content }.to eq('echo hello')
      end
    end
  end
end
