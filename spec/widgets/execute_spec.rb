describe 'the autosuggest-execute widget bound to a key' do
  let(:options) { ['bindkey "^X^E" autosuggest-execute'] }

  it 'accepts the suggestion and runs the line' do
    with_history('echo executed-ok') do
      session.send_string('echo ex')
      wait_for { session.content }.to eq('echo executed-ok')
      session.send_keys('C-x', 'C-e')
      wait_for { session.content }.to eq("echo executed-ok\nexecuted-ok")
    end
  end
end
