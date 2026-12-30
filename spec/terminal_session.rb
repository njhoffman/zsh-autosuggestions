require 'open3'
require 'securerandom'
require 'tmpdir'
require 'fileutils'

class TerminalSession
  ZSH_BIN = ENV['TEST_ZSH_BIN'] || 'zsh'

  # A widget that only counts its runs in $ZDOTDIR/.sentinel, bound in every
  # keymap to a key no terminal sends (see #sync). Its name starts with _, so
  # the plugin never wraps it.
  SENTINEL_KEY = %w[1b 5b 39 39 7e].freeze # ESC [ 9 9 ~
  # It writes b while an async request is pending, else . (see #settle).
  SENTINEL_SETUP = "_zas_sentinel() { print -rn ${${_ZSH_AUTOSUGGEST_ASYNC_FD-}:+b}${${_ZSH_AUTOSUGGEST_ASYNC_FD-}:-.} " \
                   ">>| $ZDOTDIR/.sentinel }; zle -N _zas_sentinel; " \
                   "for m in emacs viins vicmd; do bindkey -M $m '\\e[99~' _zas_sentinel; done; unset m"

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

  # Press the sentinel key and wait until its widget ran: zle has then handled
  # every key sent before it. A check that nothing changed after some keys
  # runs after this, so it can't pass because the keys were never handled.
  def sync
    file = File.join(@state_dir, '.sentinel')
    before = File.exist?(file) ? File.size(file) : 0
    tmux('send-keys', '-t', '0', '-H', *SENTINEL_KEY)
    50.times do
      return self if File.exist?(file) && File.size(file) > before

      sleep 0.1
    end
    raise 'the sentinel key was not handled within 5 s'
  end

  # Wait until zle has handled every key sent and no async request is
  # pending, so a check that nothing changed can't pass on an answer still to
  # come. The polls are spaced: zle runs the response handler only when no
  # key is waiting.
  def settle
    25.times do
      sync
      return self if File.read(File.join(@state_dir, '.sentinel'))[-1] == '.'

      sleep 0.2
    end
    raise 'an async request was still pending after 5 s'
  end

  # Clear the screen and wait until the prompt is on the top row (its line
  # may hold a suggestion for the empty line, with ZSH_AUTOSUGGEST_EMPTY_BUFFER,
  # long enough to wrap). A key sent while the last command was still ending
  # can be lost (the prompt sets the terminal up again): press it again each second.
  def clear_screen
    30.times do |i|
      send_keys('C-l') if (i % 10).zero?
      sleep 0.1
      return self if cursor[1].zero?
    end
    raise "the screen did not clear within 3 s: #{content.inspect}"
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
