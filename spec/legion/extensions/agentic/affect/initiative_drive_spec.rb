# frozen_string_literal: true

require 'legion/extensions/agentic/affect/initiative_drive'

RSpec.describe Legion::Extensions::Agentic::Affect, '.initiative_drive' do
  def assess(reports: [], uncertainty: 1.0, inferred: true, **)
    described_class.initiative_drive(reports: reports, uncertainty: uncertainty, inferred: inferred, **)
  end

  let(:helped) { { id: '1' * 64, source: 'human', kind: 'benefit', success: true } }
  let(:missed) { helped.merge(id: '2' * 64, success: false) }

  it 'prioritizes clarification only for an uncertain inference with no reports' do
    expect(assess).to include(clarification_bonus: 0.05, reason: :early_imprint, reports: 0, prediction_error: 0.0)
    expect(assess(inferred: false)[:clarification_bonus]).to eq(0.0)
    expect(assess(uncertainty: 0.5)[:clarification_bonus]).to eq(0.0)
    expect(assess(reports: [helped])[:clarification_bonus]).to eq(0.0)
  end

  it 'responds to an unexpected miss even after imprint and recovers on later success' do
    concern = assess(reports: [helped, missed], uncertainty: 0.0)
    expect(concern).to include(reason: :negative_surprise, reports: 2)
    expect(concern[:prediction_error]).to be_negative
    expect(concern[:clarification_bonus]).to be_positive
    recovery = assess(reports: [missed, helped], uncertainty: 0.0)
    expect(recovery).to include(reason: :neutral, clarification_bonus: 0.0)
  end

  it 'never turns a generation, technical event or idle evaluation into a human report' do
    invalid = [helped.merge(kind: 'check'), helped.merge(source: 'assistant'), helped.merge(generated: true),
               helped.merge(replayed: true), helped.merge(success: 'true'), nil]
    4.times { expect(assess(reports: invalid)).to eq(assess) }
    expect(assess(reports: [missed] * 5)).to eq(assess(reports: [missed]))
    expect(assess[:reports]).to eq(0)
  end
end
