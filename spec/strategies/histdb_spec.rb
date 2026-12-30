require 'open3'
require 'tmpdir'

# The histdb strategies over a synthetic zsh-histdb database (never a real
# user's history). Most examples call a strategy in a plain zsh, the way the
# fetch does; one runs it in a terminal session.
describe 'the histdb strategies' do
  SCHEMA = <<~SQL.freeze
    CREATE TABLE commands (id INTEGER PRIMARY KEY AUTOINCREMENT, argv TEXT, UNIQUE(argv) ON CONFLICT IGNORE);
    CREATE TABLE places (id INTEGER PRIMARY KEY AUTOINCREMENT, host TEXT, dir TEXT, UNIQUE(host, dir) ON CONFLICT IGNORE);
    CREATE TABLE history (id INTEGER PRIMARY KEY AUTOINCREMENT, session INT, command_id INT, place_id INT,
                          exit_status INT, start_time INT, duration INT);
  SQL

  # zsh-histdb's own query function, as the strategies call it
  HISTDB_QUERY = '_histdb_query() { sqlite3 -batch -noheader "$HISTDB_FILE" "$@" }'.freeze

  let(:tmp) { Dir.mktmpdir }
  let(:db) { File.join(tmp, 'history.db') }

  before do
    require_tool('sqlite3')
    sql(SCHEMA)
  end

  after { FileUtils.rm_rf(tmp) }

  def sql(text)
    _out, err, status = Open3.capture3('sqlite3', '-batch', db, stdin_data: text)
    raise "sqlite3: #{err}" unless status.success?
  end

  def quote(text)
    text.nil? ? 'NULL' : "'#{text.to_s.gsub("'", "''")}'"
  end

  def add(argv, dir, start, host: 'here', status: 0)
    sql(<<~SQL)
      INSERT INTO commands (argv) VALUES (#{quote(argv)});
      INSERT INTO places (host, dir) VALUES (#{quote(host)}, #{quote(dir)});
      INSERT INTO history (session, command_id, place_id, exit_status, start_time)
        SELECT 1, commands.id, places.id, #{status.nil? ? 'NULL' : status}, #{start} FROM commands, places
         WHERE argv = #{quote(argv)} AND host = #{quote(host)} AND dir = #{quote(dir)};
    SQL
  end

  def suggest(prefix, pwd, strategy = 'histdb_top_recent', host: 'here', define_query: true, query: HISTDB_QUERY,
              setup: '')
    script = <<~ZSH
      source ./zsh-autosuggestions.zsh
      #{define_query ? query : ''}
      #{setup}
      PWD=$1 HOST=$2
      suggestion=
      _zsh_autosuggest_strategy_#{strategy} "$3"
      print -rn -- "$suggestion"
    ZSH
    out, err, = Open3.capture3({ 'HISTDB_FILE' => db }, TerminalSession::ZSH_BIN, '-f', '-c', script,
                               'zsh', pwd, host, prefix)
    expect(err).to eq('')
    out
  end

  it 'suggests the latest run of a repeated command' do
    add('git push', '/w/proj', 1)
    add('git pull', '/w/proj', 3)
    add('git push', '/w/proj', 5)
    expect(suggest('git p', '/w/proj')).to eq('git push')
  end

  it 'gives equal start times to the newer row' do
    add('make a', '/w/proj', 7)
    add('make b', '/w/proj', 7)
    expect(suggest('make', '/w/proj')).to eq('make b')
  end

  it 'prefers this directory and below it, not a sibling' do
    add('vim old', '/w/proj', 1)
    add('vim sibling', '/w/proj-old', 9)
    add('vim other', '/elsewhere', 8)
    expect(suggest('vim', '/w/proj')).to eq('vim old')
    add('vim sub', '/w/proj/src', 2)
    expect(suggest('vim', '/w/proj')).to eq('vim sub')
    # Nothing here: the latest anywhere
    expect(suggest('vim', '/none')).to eq('vim sibling')
  end

  it 'counts every directory as below /' do
    add('ls a', '/x', 1)
    add('ls b', '/y/z', 2)
    add('ls c', '/', 0)
    expect(suggest('ls', '/')).to eq('ls b')
  end

  it 'quotes quotes in paths and in the prefix' do
    add("echo 'hi'", "/w/it's", 1)
    add("echo 'later'", '/w', 2)
    expect(suggest("echo '", "/w/it's")).to eq("echo 'hi'")
  end

  it 'takes % and _ literally, and case matters' do
    add('echo 50 apples', '/w', 2)
    add('echo 50% off', '/w', 1)
    add('axb', '/w', 3)
    add('git status', '/w', 4)
    expect(suggest('echo 50%', '/w')).to eq('echo 50% off')
    expect(suggest('a_b', '/w')).to eq('')
    expect(suggest('Git', '/w')).to eq('')
  end

  it 'prefers this host within the same place' do
    add('ssh old', '/w', 1, host: 'here')
    add('ssh new', '/w', 5, host: 'laptop')
    expect(suggest('ssh', '/w')).to eq('ssh old')
    # Here (any host) still beats this host elsewhere
    add('ssh away', '/away', 9, host: 'here')
    expect(suggest('ssh', '/w')).to eq('ssh old')
    # Nowhere here: this host's latest before another host's
    add('ssh far', '/far', 10, host: 'laptop')
    expect(suggest('ssh', '/none')).to eq('ssh away')
  end

  it 'skips failed and unfinished commands' do
    add('rm ok', '/w', 1)
    add('rm failed', '/w', 2, status: 1)
    add('rm running', '/w', 3, status: nil)
    expect(suggest('rm', '/w')).to eq('rm ok')
  end

  it 'ranks by count here, and by place then count for histdb_frequent_any' do
    add('cat a', '/w/proj', 1)
    add('cat b', '/w/proj-old', 2)
    add('cat b', '/w/proj-old', 3)
    add('cat c', '/w/proj', 4)
    # Same count here: the more recent
    expect(suggest('cat', '/w/proj', 'histdb_recent_here')).to eq('cat c')
    # Exactly here first, despite cat b's higher count in one directory
    expect(suggest('cat', '/w/proj', 'histdb_frequent_any')).to eq('cat c')
    expect(suggest('cat', '/none', 'histdb_frequent_any')).to eq('cat b')
  end

  it 'ranks a command run more often here above a more recent one (histdb_recent_here)' do
    add('cat a', '/w/proj', 1)
    add('cat a', '/w/proj', 2)
    add('cat c', '/w/proj', 3)
    expect(suggest('cat', '/w/proj', 'histdb_recent_here')).to eq('cat a')
  end

  it 'suggests nothing without zsh-histdb loaded' do
    add('git push', '/w', 1)
    expect(suggest('git', '/w', define_query: false)).to eq('')
  end

  context 'in a terminal session' do
    let(:options) { ["HISTDB_FILE=#{db}", HISTDB_QUERY, 'ZSH_AUTOSUGGEST_STRATEGY=(histdb_top_recent)'] }

    it 'shows the suggestion' do
      add('echo from-histdb', Dir.pwd, 1, host: `hostname`.strip)
      session.send_string('echo f')
      wait_for { session.content }.to eq('echo from-histdb')
    end
  end

  describe 'review fixes' do
    it 'ignores case with ZSH_AUTOSUGGEST_CASE_INSENSITIVE' do
      add('git status', '/w', 1)
      expect(suggest('GIT s', '/w', setup: 'ZSH_AUTOSUGGEST_CASE_INSENSITIVE=1')).to eq('git status')
      expect(suggest('GIT s', '/w')).to eq('')
    end

    it 'skips commands matching ZSH_AUTOSUGGEST_HISTORY_IGNORE for an older one' do
      add('git push', '/w', 1)
      add('git pull', '/w', 2)
      expect(suggest('git p', '/w', setup: 'ZSH_AUTOSUGGEST_HISTORY_IGNORE="git pull"')).to eq('git push')
    end

    it 'falls back to an older row with ZSH_AUTOSUGGEST_EXISTING_PATHS' do
      add('cat /etc/hostname', '/w', 1)
      add('cat /zas-gone/file', '/w', 2)
      expect(suggest('cat ', '/w', setup: 'ZSH_AUTOSUGGEST_EXISTING_PATHS=1')).to eq('cat /etc/hostname')
      expect(suggest('cat ', '/w')).to eq('cat /zas-gone/file')
    end

    it 'keeps the newlines of a multi-line command' do
      add("for x in a b\ndo echo $x\ndone", '/w', 1)
      expect(suggest('for x', '/w')).to eq("for x in a b\ndo echo $x\ndone")
    end

    it 'keeps multibyte characters' do
      add('echo héllo 日本 ✓', '/w', 1)
      expect(suggest('echo h', '/w')).to eq('echo héllo 日本 ✓')
    end

    it "does not offer zsh-histdb's error text" do
      failing = '_histdb_query() { print -r -- "error in SELECT 1"; return 0 }'
      expect(suggest('e', '/w', query: failing)).to eq('')
    end
  end

end
