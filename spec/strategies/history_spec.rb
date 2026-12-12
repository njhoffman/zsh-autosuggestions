require 'strategies/special_characters_helper'

describe 'the `history` suggestion strategy' do
  it 'suggests the last matching history entry' do
    with_history('ls foo', 'ls bar', 'echo baz') do
      session.send_string('ls')
      wait_for { session.content }.to eq('ls bar')
    end
  end

  context 'when ZSH_AUTOSUGGEST_HISTORY_IGNORE is set to a pattern' do
    let(:options) { ['ZSH_AUTOSUGGEST_HISTORY_IGNORE="* bar"'] }

    it 'does not make suggestions that match the pattern' do
      with_history('ls foo', 'ls bar', 'echo baz') do
        session.send_string('ls')
        wait_for { session.content }.to eq('ls foo')
      end
    end
  end

  include_examples 'special characters'
end

describe 'the history strategy after a miss (sync mode caches it)' do
  let(:options) { ['unset ZSH_AUTOSUGGEST_USE_ASYNC'] }

  it 'suggests an entry added after the miss' do
    with_history('echo hello') do
      session.send_string('zzq')
      sleep 0.5
      expect(session.content).to eq('zzq')
      session.send_keys('C-u')
      session.run_command('zzq=1')
      session.clear_screen
      session.send_string('zzq')
      wait_for { session.content }.to eq('zzq=1')
    end
  end

  it 'still suggests for a shorter prefix after a longer one missed' do
    with_history('echo hello') do
      session.send_string('echo hellx')
      sleep 0.5
      expect(session.content).to eq('echo hellx')
      session.send_keys('BSpace')
      wait_for { session.content }.to eq('echo hello')
    end
  end
end
