# frozen_string_literal: true

require 'legion/extensions/agentic/affect/fatigue/actors/update_fatigue'

RSpec.describe Legion::Extensions::Agentic::Affect::Fatigue::Actor::UpdateFatigue do
  subject(:actor) { described_class.allocate }

  it 'selects the native runner without generating tasks or subtasks' do
    expect(actor.runner_class).to eq(Legion::Extensions::Agentic::Affect::Fatigue::Runners::Fatigue)
    expect(actor.function).to eq(:update_fatigue)
    expect(actor.runner_class.public_instance_methods(false)).to include(actor.function)
    expect(actor.use_runner?).to be(true)
    expect(actor.check_subtask?).to be(false)
    expect(actor.generate_task?).to be(false)
    expect(actor.run_now?).to be(false)
  end

  it 'uses the configured positive interval' do
    expect(actor.time).to eq(60)
    Legion::Settings.with_overlay(extensions: { agentic: { affect: { fatigue: { interval_seconds: 75 } } } }) do
      expect(actor.time).to eq(75)
    end
    Legion::Settings.with_overlay(extensions: { agentic: { affect: { fatigue: { interval_seconds: 0 } } } }) do
      expect { actor.time }.to raise_error(ArgumentError, /interval_seconds/)
    end
  end
end
