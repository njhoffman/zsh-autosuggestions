require 'strategies/special_characters_helper'

describe 'the `match_prev_cmd` strategy' do
  let(:options) { ['ZSH_AUTOSUGGEST_STRATEGY=match_prev_cmd'] }

  let(:history) { [
    'echo what',
    'ls foo',
    'echo what',
    'ls bar',
    'ls baz',
    'echo what'
  ] }

  it 'suggests the last matching history entry after the previous command' do
    with_history(*history) do
      session.send_string('ls')
      wait_for { session.content }.to eq('ls bar')
    end
  end

  context 'when ZSH_AUTOSUGGEST_HISTORY_IGNORE is set to a pattern' do
    let(:options) { ['ZSH_AUTOSUGGEST_STRATEGY=match_prev_cmd', 'ZSH_AUTOSUGGEST_HISTORY_IGNORE="* bar"'] }

    it 'does not make suggestions that match the pattern' do
      with_history(*history) do
        session.send_string('ls')
        wait_for { session.content }.to eq('ls foo')
      end
    end
  end

  context 'when the previous command contains glob characters' do
    it 'matches it literally' do
      with_history('ls *.txt', 'echo one', 'pwd', 'echo two', 'ls *.txt') do
        session.send_string('echo')
        wait_for { session.content }.to eq('echo one')
      end
    end
  end

  context 'when the previous command contains quotes' do
    it 'matches it literally' do
      with_history('print "a b"', 'echo one', 'pwd', 'echo two', 'print "a b"') do
        session.send_string('echo')
        wait_for { session.content }.to eq('echo one')
      end
    end
  end

  include_examples 'special characters'
end

describe 'ZSH_AUTOSUGGEST_MATCH_PREV_MAX_CMDS' do
  # 'ls foo' followed 'echo what' before, but it is the third match for 'ls'
  let(:history) { ['echo what', 'ls foo', 'ls a', 'ls b', 'echo what'] }

  {
    '2' => 'ls b',    # looks at 'ls b' and 'ls a' only: the latest match
    '0' => 'ls b',    # no previous-command matching: the latest match
    '3' => 'ls foo',
    '-1' => 'ls foo', # every match
    'x' => 'ls foo'   # not a number: the default, 200
  }.each do |max, expected|
    context "set to #{max}" do
      let(:options) { ['ZSH_AUTOSUGGEST_STRATEGY=match_prev_cmd', "ZSH_AUTOSUGGEST_MATCH_PREV_MAX_CMDS=#{max}"] }

      it "suggests #{expected}" do
        with_history(*history) do
          session.send_string('ls')
          wait_for { session.content }.to eq(expected)
        end
      end
    end
  end
end

describe 'ZSH_AUTOSUGGEST_MATCH_PREV_MAX_CMDS set to 0 with ZSH_AUTOSUGGEST_EXISTING_PATHS' do
  let(:options) do
    ['ZSH_AUTOSUGGEST_STRATEGY=match_prev_cmd', 'ZSH_AUTOSUGGEST_MATCH_PREV_MAX_CMDS=0', 'ZSH_AUTOSUGGEST_EXISTING_PATHS=1']
  end

  it 'suggests the latest match that names an existing path' do
    with_history('cat /etc/hostname', 'echo x', 'cat /zas-gone/file') do
      session.send_string('cat ')
      wait_for { session.content }.to eq('cat /etc/hostname')
    end
  end
end
