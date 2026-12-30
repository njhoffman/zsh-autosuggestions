require 'open3'
require 'securerandom'
require 'tmpdir'
require 'fileutils'

class TerminalSession
  ZSH_BIN = ENV['TEST_ZSH_BIN'] || 'zsh'

  def initialize(opts = {})
    opts = {
      width: 80,
      height: 24,
      prompt: '',
      term: 'xterm-256color',
      zsh_bin: ZSH_BIN
    }.merge(opts)

    @opts = opts

    # Keep test shells out of any history file inherited from the environment,
    # and keep zle in the emacs keymap (zsh picks vi mode from EDITOR/VISUAL).
    # ZDOTDIR and XDG_STATE_HOME point at a directory of the session's own, so
    # compinit's dump (~/.zcompdump) and the recorder's file stay out of $HOME.
    @state_dir = Dir.mktmpdir('zas-session-')
    cmd="HISTFILE= SHELL_HISTORY=off EDITOR= VISUAL= ZDOTDIR=#{@state_dir} XDG_STATE_HOME=#{@state_dir} PS1=\"#{opts[:prompt]}\" TERM=#{opts[:term]} #{ZSH_BIN} -f"
    tmux('new-session', '-d', '-x', opts[:width].to_s, '-y', opts[:height].to_s, cmd)
  end

  def tmux_socket_name
    @tmux_socket_name ||= SecureRandom.hex(6)
  end

  def run_command(command)
    send_string(command)
    send_keys('enter')

    self
  end

  def send_string(str)
    tmux('send-keys', '-t', '0', '-l', '--', str)

    self
  end

  def send_keys(*keys)
    tmux('send-keys', '-t', '0', *keys)

    self
  end

  def paste_string(str)
    tmux('set-buffer', '--', str)
    tmux('paste-buffer', '-dpr', '-t', '0')

    self
  end

  def content(esc_seqs: false)
    args = %w[capture-pane -p -t 0]
    args << '-e' if esc_seqs
    tmux(*args).strip
  end

  def clear_screen
    send_keys('C-l')

    i = 0
    until content == opts[:prompt] || i > 20 do
      sleep(0.1)
      i = i + 1
    end

    self
  end

  def destroy
    tmux('kill-session')
    FileUtils.rm_rf(@state_dir) if @state_dir
  end

  def cursor
    tmux('display-message', '-t', '0', '-p', '#{cursor_x},#{cursor_y}').
      strip.
      split(',').
      map(&:to_i)
  end

  def attach!
    system('tmux', '-u', '-L', tmux_socket_name, 'attach-session')
  end

  private

  attr_reader :opts

  # Run tmux with these arguments as they are (no shell between, so any
  # text, quotes included, reaches the pane as typed)
  def tmux(*args)
    out, err, status = Open3.capture3('tmux', '-u', '-L', tmux_socket_name, *args)

    raise("tmux error running #{args.inspect}: #{err}") unless status.success?

    out
  end
end
