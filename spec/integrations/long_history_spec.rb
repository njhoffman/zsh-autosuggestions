# The strategies check the 128 newest entries one by one, then look through
# the whole history; zsh -f keeps 30, so these need a larger history
describe 'a history longer than the 128 entries checked first' do
  let(:fillers) { (1..200).map { |i| "echo filler #{i}" } }

  [['unset ZSH_AUTOSUGGEST_USE_ASYNC'], []].each do |async|
    context(async.empty? ? 'asynchronously' : 'synchronously') do
      it 'suggests an older match (history)' do
        with_history('ls old target', *fillers, size: 1000) do
          session.send_string('ls o')
          wait_for { session.content }.to eq('ls old target')
        end
      end

      context 'with ZSH_AUTOSUGGEST_EXISTING_COMMANDS' do
        let(:options) { async + ['ZSH_AUTOSUGGEST_EXISTING_COMMANDS=1', 'zas-fn() { }'] }

        it 'skips an older match that is gone for one that exists (history)' do
          with_history('zas-fn x', 'zasgone x', *fillers, size: 1000) do
            session.send_string('zas')
            wait_for { session.content }.to eq('zas-fn x')
          end
        end
      end

      context 'with the match_prev_cmd strategy' do
        let(:options) { async + ['ZSH_AUTOSUGGEST_STRATEGY=match_prev_cmd'] }

        it 'suggests what followed the previous command in an older entry' do
          with_history('echo what', 'ls after', 'ls other', *fillers, 'echo what', size: 1000) do
            session.send_string('ls')
            wait_for { session.content }.to eq('ls after')
          end
        end
      end

      context 'with the pipe strategy' do
        let(:options) { async + ['ZSH_AUTOSUGGEST_STRATEGY=(pipe)'] }

        it 'walks past a newer match that gives no tail' do
          with_history('ls | grep foo', *fillers, 'ls | sort | xargs grep bar', size: 1000) do
            session.send_string('ps | gr')
            wait_for { session.content }.to eq('ps | grep foo')
          end
        end

        it 'walks past a newer match beyond the first 128 that gives no tail' do
          with_history('ls | grep foo', 'ls | sort | xargs grep bar', *fillers, size: 1000) do
            session.send_string('ps | gr')
            wait_for { session.content }.to eq('ps | grep foo')
          end
        end
      end

      context 'with ZSH_AUTOSUGGEST_COMMON_PREFIX' do
        let(:options) { async + ['ZSH_AUTOSUGGEST_COMMON_PREFIX=1'] }

        it 'shares only among the 128 newest entries' do
          with_history('git checkout z', *fillers.first(130), 'git commit -m a1', 'git commit -m a2', size: 1000) do
            session.send_string('git c')
            wait_for { session.content }.to eq('git commit -m a')
          end
        end
      end
    end
  end
end
