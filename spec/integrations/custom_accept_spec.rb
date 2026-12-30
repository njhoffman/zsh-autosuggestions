# A user widget that accepts through .accept-line is wrapped as one that
# modifies the buffer, and the wrapper fetched again after it
describe 'a user widget that accepts the line' do
  let(:options) { ['my-enter() { zle .accept-line }', 'zle -N my-enter', "bindkey '^M' my-enter"] }

  it 'leaves no suggestion on the finished line' do
    with_history('echo hello world') do
      session.send_string('echo h')
      wait_for { session.content }.to eq('echo hello world')
      session.send_keys('C-m')
      wait_for { session.content }.to eq("echo h\nh")
    end
  end
end
