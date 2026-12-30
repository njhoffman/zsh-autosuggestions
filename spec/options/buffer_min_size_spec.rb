describe 'a suggestion when ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE is set' do
  let(:options) { ['ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE=5'] }

  around do |example|
    with_history('echo foobar') { example.run }
  end

  it 'is not provided while the buffer is shorter' do
    session.send_string('echo')
    sleep 1
    expect(session.content).to eq('echo')
  end

  it 'is provided once the buffer reaches the length' do
    session.send_string('echo ')
    wait_for { session.content }.to eq('echo foobar')
  end

  it 'goes away when the buffer gets shorter again' do
    session.send_string('echo ')
    wait_for { session.content }.to eq('echo foobar')
    session.send_keys('C-h')
    wait_for { session.content }.to eq('echo')
  end
end

describe 'ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE with autosuggest-toggle' do
  let(:options) { ['ZSH_AUTOSUGGEST_BUFFER_MIN_SIZE=3', 'bindkey "^T" autosuggest-toggle'] }

  it 'fetches nothing for a shorter buffer when toggled back on' do
    with_history('echo hello world') do
      session.send_string('e')
      session.send_keys('C-t', 'C-t').sync
      sleep 0.3
      expect(session.content).to eq('e')
      session.send_string('ch')
      wait_for { session.content }.to eq('echo hello world')
    end
  end
end
