# The specs run compinit and the recorder: neither may write into the real $HOME
describe 'a test shell' do
  it "keeps compinit's dump out of $HOME" do
    home_dump = File.join(Dir.home, '.zcompdump')
    before = File.exist?(home_dump) ? File.mtime(home_dump) : nil

    session.run_command('autoload -Uz compinit && compinit -u')
    session.run_command('[[ -s $ZDOTDIR/.zcompdump && $ZDOTDIR != $HOME ]] && print -r -- dump-in-zdotdir')
    wait_for { session.content }.to include('dump-in-zdotdir')

    after = File.exist?(home_dump) ? File.mtime(home_dump) : nil
    expect(after).to eq(before)
  end
end

describe 'the spec harness' do
  it 'sends single quotes as typed' do
    session.run_command("print -r -- 'it'\"'\"'s here'")
    wait_for { session.content }.to end_with("\nit's here")
  end
end
