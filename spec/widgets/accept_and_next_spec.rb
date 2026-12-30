# accept-line-and-down-history (^O in emacs) and accept-and-infer-next-history
# run the line and load another: in the default clear widgets, they leave no
# suggestion drawn on the line they ran
describe 'the widgets that run the line and load another' do
  # echo h is in history, followed by echo next: what infer-next loads
  let(:history) { ['echo h', 'echo next', 'echo hello world'] }

  {
    'accept-line-and-down-history' => /\Aecho h\nh(\n|\z)/,
    'accept-and-infer-next-history' => /\Aecho h\nh\necho next\z/
  }.each do |widget, after|
    context widget do
      let(:options) { ["bindkey '^X^O' #{widget}"] }

      it 'leaves no suggestion on the line it ran' do
        with_history(*history) do
          session.send_string('echo h')
          wait_for { session.content }.to eq('echo hello world')
          session.send_keys('C-x', 'C-o')
          wait_for { session.content }.to match(after)
        end
      end
    end
  end
end
