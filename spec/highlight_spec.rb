require 'tmpdir'

# region_highlight exists only inside zle, so a widget dumps it to a file.
# The widget's name starts with `_`, so the plugin does not wrap it and the
# dump shows the array as it is between keystrokes.
describe 'suggestion highlighting' do
  let(:dump_file) { File.join(Dir.tmpdir, "zsh-autosuggest-highlight-#{SecureRandom.hex(4)}") }
  let(:style) { 'fg=1' }
  let(:options) { [%(ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="#{style}")] }
  let(:other_plugin) { -> {} }

  let(:after_sourcing) do
    -> do
      session.
        run_command(%(_dump_rh() { print -rl -- "${region_highlight[@]}" > #{dump_file} })).
        run_command('zle -N _dump-rh _dump_rh').
        run_command('bindkey "^X^D" _dump-rh')
      other_plugin.call
    end
  end

  after { File.delete(dump_file) if File.exist?(dump_file) }

  def region_highlight
    File.delete(dump_file) if File.exist?(dump_file)
    session.send_keys('C-x', 'C-d')
    wait_for { File.exist?(dump_file) }.to be(true)
    sleep 0.1
    File.read(dump_file).lines.map(&:chomp).reject(&:empty?)
  end

  # Entries the plugin added: tagged with its memo (zsh 5.9), or carrying the
  # style as set (`fg=1`) or as zsh 5.9 rewrites it (`fg=red`)
  def owned(entries)
    entries.select { |e| e =~ /memo=zsh-autosuggestions|fg=(1|red)\b|fg=#5a548b/ }
  end

  shared_examples 'a highlight that is removed on reset' do
    it 'keeps only the current suggestion highlighted after accepting and editing' do
      with_history('echo hello world') do
        session.send_string('echo h')
        wait_for { session.content }.to eq('echo hello world')

        session.send_keys('C-e')
        3.times { session.send_keys('BSpace') }
        wait_for { session.content }.to eq('echo hello world')

        # One entry, covering the suggestion after the 13-character buffer
        entries = owned(region_highlight)
        expect(entries.size).to eq(1), "got #{entries.inspect}"
        expect(entries.first).to start_with('13 16 ')
      end
    end
  end

  context 'with a numbered color, which zsh 5.9 rewrites to a name (#698)' do
    it_behaves_like 'a highlight that is removed on reset'
  end

  context 'with a hex color (#789)' do
    let(:style) { 'fg=#5a548b' }

    it_behaves_like 'a highlight that is removed on reset'
  end

  context 'when another plugin adds entries after ours' do
    let(:other_plugin) do
      -> do
        session.
          run_command('_fake_hl() { region_highlight+=("0 1 fg=green") }').
          run_command('zle -N _fake_hl').
          run_command('autoload -Uz add-zle-hook-widget').
          run_command('add-zle-hook-widget line-pre-redraw _fake_hl')
      end
    end

    it_behaves_like 'a highlight that is removed on reset'
  end
end
