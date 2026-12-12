# Another plugin's text in POSTDISPLAY is not a suggestion (#661)
describe 'text another widget puts in POSTDISPLAY' do
  let(:after_sourcing) do
    -> do
      session.run_command('foreign() { POSTDISPLAY=" [note]" }; zle -N foreign; bindkey ^T foreign')
    end
  end

  # Run the buffer alone (accept-line drops what follows it) to see it
  def run_buffer
    session.send_keys('C-a')
    session.send_string('print -r -- ')
    session.send_keys('enter')
  end

  it 'is not accepted' do
    with_history('echo hello') do
      session.send_string('echo')
      wait_for { session.content }.to eq('echo hello')
      session.send_keys('C-t')
      wait_for { session.content }.to eq('echo [note]')
      session.send_keys('C-e')
      sleep 0.3
      run_buffer
      wait_for { session.content }.to end_with("\necho")
    end
  end

  it 'is not partially accepted' do
    with_history('echo hello') do
      session.send_string('echo')
      wait_for { session.content }.to eq('echo hello')
      session.send_keys('C-t')
      wait_for { session.content }.to eq('echo [note]')
      session.send_keys('escape', 'f')
      sleep 0.3
      run_buffer
      wait_for { session.content }.to end_with("\necho")
    end
  end

  it 'is neither cleared nor replaced while typing, and not styled' do
    with_history('echo hello') do
      session.send_keys('C-t')
      session.send_string('ech')
      sleep 0.5
      expect(session.content).to eq('ech [note]')
      expect(session.content(esc_seqs: true)).to eq('ech [note]')
    end
  end
end
