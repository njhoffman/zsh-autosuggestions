describe 'the README FAQ widget that accepts without moving the cursor' do
  let(:options) do
    ['ZSH_AUTOSUGGEST_IGNORE_WIDGETS+=(accept-keep-cursor)',
     'accept-keep-cursor() { local -i cursor=$CURSOR; CURSOR=$#BUFFER; zle autosuggest-accept; CURSOR=$cursor }',
     'zle -N accept-keep-cursor', 'bindkey "^T" accept-keep-cursor']
  end

  it 'accepts the suggestion and leaves the cursor where it was' do
    with_history('echo hello world') do
      session.send_string('echo h')
      wait_for { session.content }.to eq('echo hello world')
      session.send_keys('C-b')
      session.send_keys('C-t')
      wait_for { session.cursor }.to eq([5, 0])
      session.send_string('X')
      wait_for { session.content }.to eq('echo Xhello world')
    end
  end
end
