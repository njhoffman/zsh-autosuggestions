describe 'ZSH_AUTOSUGGEST_CASE_INSENSITIVE' do
  context 'when unset' do
    it 'matches case' do
      with_history('echo Hello') do
        session.send_string('echo h')
        sleep 1
        expect(session.content).to eq('echo h')
      end
    end
  end

  shared_examples 'case-insensitive' do
    it 'suggests an entry in another case, after the typed text' do
      with_history('echo Hello') do
        session.send_string('echo h')
        wait_for { session.content }.to eq('echo hello')
      end
    end

    it 'accepts the entry as it is in history' do
      with_history('echo Hello') do
        session.send_string('echo h')
        wait_for { session.content }.to eq('echo hello')
        session.send_keys('C-e')
        wait_for { session.content }.to eq('echo Hello')
        session.send_keys('enter')
        wait_for { session.content }.to end_with("\nHello")
      end
    end

    it 'keeps the typed case on a partial accept' do
      with_history('ECHO one two') do
        session.send_string('echo o')
        wait_for { session.content }.to eq('echo one two')
        session.send_keys('escape', 'f')
        wait_for { session.cursor }.to eq([9, 0])
        session.send_keys('C-k', 'enter')
        wait_for { session.content }.to end_with("\none")
      end
    end
  end

  %w[history match_prev_cmd].each do |strategy|
    context "with the #{strategy} strategy" do
      let(:options) { ['ZSH_AUTOSUGGEST_CASE_INSENSITIVE=1', "ZSH_AUTOSUGGEST_STRATEGY=#{strategy}"] }

      it_behaves_like 'case-insensitive'
    end
  end
end
