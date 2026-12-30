context 'with some items in the kill ring' do
  before do
    session.
      send_string('echo foo').
      send_keys('C-u').
      send_string('echo bar').
      send_keys('C-u')
  end

  describe '`yank-pop`' do
    it 'should cycle through all items in the kill ring' do
      session.send_keys('C-y')
      wait_for { session.content }.to eq('echo bar')

      session.send_keys('escape').send_keys('y')
      wait_for { session.content }.to eq('echo foo')

      session.send_keys('escape').send_keys('y')
      wait_for { session.content }.to eq('echo bar')
    end
  end
end


describe 'consecutive kills' do
  shared_examples 'appending to the cut buffer' do
    it 'yanks both killed words together' do
      session.send_string('echo foo bar baz')
      sleep 0.3

      # Leave time between the kills for an async response to arrive
      session.send_keys('C-w')
      sleep 0.3
      session.send_keys('C-w')
      wait_for { session.content }.to eq('echo foo')
      sleep 0.3

      session.send_keys('C-y')
      wait_for { session.content }.to eq('echo foo bar baz')
    end
  end

  context 'in async mode' do
    it_behaves_like 'appending to the cut buffer'

    it 'fetches a suggestion again with the next widget that is not a kill' do
      with_history('echo foo bar baz') do
        session.send_string('echo foo bar')
        wait_for { session.content }.to eq('echo foo bar baz')

        session.send_keys('C-w')
        sleep 0.3
        expect(session.content).to eq('echo foo')

        session.send_string('b')
        wait_for { session.content }.to eq('echo foo bar baz')
      end
    end
  end

  context 'in sync mode' do
    let(:options) { ['unset ZSH_AUTOSUGGEST_USE_ASYNC'] }

    it_behaves_like 'appending to the cut buffer'
  end
end

describe 'a custom kill widget in ZSH_AUTOSUGGEST_ZLE_KILL_WIDGETS' do
  let(:options) do
    ['my-kill() { zle .backward-kill-word }', 'zle -N my-kill', 'bindkey "^T" my-kill',
     'ZSH_AUTOSUGGEST_ZLE_KILL_WIDGETS+=(my-kill)']
  end

  it 'appends consecutive kills to one cut buffer entry' do
    session.send_string('echo foo bar baz')
    sleep 0.3
    session.send_keys('C-t')
    sleep 0.3
    session.send_keys('C-t')
    wait_for { session.content }.to eq('echo foo')
    sleep 0.3

    session.send_keys('C-y')
    wait_for { session.content }.to eq('echo foo bar baz')
  end
end

# yank and yank-pop were ignored, so a suggestion shown before a yank stayed
# on screen for the new buffer, and accepting it ran a different line
describe 'a yank' do
  shared_examples 'yanking' do
    it 'replaces the suggestion with one for the new buffer' do
      with_history('echo hello world') do
        session.send_string('xyz').send_keys('C-u').send_string('ec')
        wait_for { session.content }.to eq('echo hello world')

        session.send_keys('C-y')
        wait_for { session.content }.to eq('ecxyz')
        sleep 0.3
        expect(session.content).to eq('ecxyz')
      end
    end

    it 'leaves yank-pop working after a suggestion arrives' do
      with_history('echo bar baz') do
        session.send_string('echo foo').send_keys('C-u')
        session.send_string('echo bar').send_keys('C-u')
        wait_for { session.content }.to eq('')

        session.send_keys('C-y')
        wait_for { session.content }.to eq('echo bar baz')
        sleep 0.3

        session.send_keys('escape').send_keys('y')
        wait_for { session.content }.to eq('echo foo')
        sleep 0.3

        session.send_keys('escape').send_keys('y')
        wait_for { session.content }.to eq('echo bar baz')
      end
    end

    it 'does nothing for yank-pop that follows no yank' do
      session.send_string('echo foo').send_keys('C-u')
      session.send_string('echo bar').send_keys('C-u')
      session.send_string('ls ')
      wait_for { session.content }.to eq('ls')

      session.send_keys('escape').send_keys('y')
      sleep 0.3
      session.send_string('x')
      wait_for { session.content }.to eq('ls x')
    end
  end

  context 'in async mode' do
    it_behaves_like 'yanking'
  end

  context 'in sync mode' do
    let(:options) { ['unset ZSH_AUTOSUGGEST_USE_ASYNC'] }

    it_behaves_like 'yanking'
  end
end
