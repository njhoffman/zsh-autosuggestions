context 'with zle-line-init unignored' do
  let(:after_sourcing) do
    -> do
      session.
        run_command('setopt extendedglob').
        run_command('ZSH_AUTOSUGGEST_IGNORE_WIDGETS=(${(@)ZSH_AUTOSUGGEST_IGNORE_WIDGETS:#zle-\*} zle-\^line-init)').
        run_command('zle-line-init() { BUFFER="echo" }')
    end
  end

  it 'should fetch a suggestion on each line initialization' do
    with_history('echo foo') do
      session.run_command('zle -N zle-line-init')
      wait_for { session.content }.to end_with('echo foo')
    end
  end
end

describe 'a line the prompt starts with' do
  [['unset ZSH_AUTOSUGGEST_USE_ASYNC'], []].each do |async|
    context(async.empty? ? 'asynchronously' : 'synchronously') do
      let(:options) { async + ['bindkey "^T" push-line'] }

      it 'gets a suggestion after push-line' do
        with_history('echo hello world') do
          session.send_string('echo hel')
          wait_for { session.content }.to eq('echo hello world')
          session.send_keys('C-t')
          session.send_string('true')
          session.send_keys('enter')
          wait_for { session.content }.to end_with("\necho hello world")
        end
      end

      it 'gets a suggestion after print -z' do
        with_history('echo hello world') do
          session.run_command('print -z "echo hel"')
          wait_for { session.content }.to end_with("\necho hello world")
        end
      end
    end
  end

  context 'longer than ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE' do
    let(:options) { ['ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=4'] }

    it 'gets none' do
      with_history('echo hello world') do
        session.run_command('print -z "echo hel"')
        wait_for { session.content }.to end_with("\necho hel")
        sleep 0.5
        expect(session.content).to end_with("\necho hel")
      end
    end
  end
end
