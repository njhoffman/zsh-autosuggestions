require 'fileutils'
require 'tmpdir'

# The completion strategy under zsh-autocomplete, which redefines complete-word
# (#751, #726). Pinned in the Makefile and fetched by `make deps`; skipped
# when missing. Its cache (it clones zsh-async there) and state stay in vendor/.
PLUGINS_DIR = File.expand_path('../../vendor/plugins', __dir__) unless defined?(PLUGINS_DIR)
autocomplete = File.join(PLUGINS_DIR, 'zsh-autocomplete', 'zsh-autocomplete.plugin.zsh')

describe 'the completion strategy with zsh-autocomplete',
         skip: (File.exist?(autocomplete) ? false : "#{autocomplete} missing (make deps)") do
  let(:term_opts) { { width: 100 } }

  # Made when the session starts (the shared context's around hook runs first)
  let(:dir) do
    Dir.mktmpdir.tap { |d| Dir.mkdir(File.join(d, 'somedir_unique')) }
  end

  after { FileUtils.rm_rf(dir) }

  let(:before_sourcing) do
    -> do
      session.run_command(
        "export XDG_CACHE_HOME=#{PLUGINS_DIR}/.cache XDG_STATE_HOME=#{PLUGINS_DIR}/.state; " \
        "source #{autocomplete}"
      )
    end
  end

  # After the plugin's relative `source`
  let(:after_sourcing) { -> { session.run_command("cd #{dir}") } }

  [['unset ZSH_AUTOSUGGEST_USE_ASYNC'], []].each do |async|
    context(async.empty? ? 'asynchronously' : 'synchronously') do
      let(:options) { ['ZSH_AUTOSUGGEST_STRATEGY=(completion)', *async] }

      it 'suggests a completion' do
        session.send_string('ls somedir_u')
        wait_for { session.content.lines.first.to_s.rstrip }.to eq('ls somedir_unique/')
      end
    end
  end
end
