# frozen_string_literal: true

require 'legion/extensions/agentic/affect/reappraisal/actors/auto_regulate'

RSpec.describe Legion::Extensions::Agentic::Affect::Reappraisal::Actor::AutoRegulate do
  subject(:actor) { described_class.new }

  describe '#runner_class' do
    it { expect(actor.runner_class).to eq Legion::Extensions::Agentic::Affect::Reappraisal::Runners::CognitiveReappraisal }
  end

  describe '#runner_function' do
    it { expect(actor.runner_function).to eq 'regulate_pending_events' }
  end

  describe '#time' do
    it { expect(actor.time).to eq 300 }

    it 'uses the reappraisal interval at startup and rejects nonpositive intervals' do
      Legion::Settings.with_overlay(extensions: { agentic: { affect: { reappraisal: { interval_seconds: 120 } } } }) do
        expect(actor.time).to eq(120)
      end
      Legion::Settings.with_overlay(extensions: { agentic: { affect: { reappraisal: { interval_seconds: 0 } } } }) do
        expect { actor.time }.to raise_error(ArgumentError, /interval_seconds/)
      end
    end
  end

  describe '#run_now?' do
    it { expect(actor.run_now?).to be false }
  end

  describe '#use_runner?' do
    it { expect(actor.use_runner?).to be false }
  end

  describe '#check_subtask?' do
    it { expect(actor.check_subtask?).to be false }
  end

  describe '#generate_task?' do
    it { expect(actor.generate_task?).to be false }
  end
end
