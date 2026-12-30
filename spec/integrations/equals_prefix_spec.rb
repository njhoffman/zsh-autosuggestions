# EQUALS (on under emulate -L zsh) expands a pattern word that starts with =
# as =cmd: typed text starting with = made each strategy print
# "zz* not found" and give up
describe 'a buffer that starts with =' do
  [['unset ZSH_AUTOSUGGEST_USE_ASYNC'], []].each do |async|
    context(async.empty? ? 'asynchronously' : 'synchronously') do
      let(:options) { async + ['ZSH_AUTOSUGGEST_STRATEGY=(history pipe history_words)'] }

      it 'gets its suggestion, with no error' do
        with_history('=ls -l', 'x | =ls') do
          session.send_string('=l')
          wait_for { session.content }.to eq('=ls -l')
          session.send_keys('C-u').send_string('=zz')
          session.sync
          sleep 0.3
          expect(session.content).to eq('=zz')
          session.send_keys('C-u').send_string('y | =l')
          wait_for { session.content }.to eq('y | =ls')
        end
      end
    end
  end
end
