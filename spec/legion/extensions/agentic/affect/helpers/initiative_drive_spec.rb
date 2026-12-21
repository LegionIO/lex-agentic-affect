# frozen_string_literal: true

require 'legion/extensions/agentic/affect/helpers/initiative_drive'

RSpec.describe Legion::Extensions::Agentic::Affect::Helpers::InitiativeDrive, '.call' do
  def assess(reports: [], uncertainty: 1.0, inferred: true, **)
    described_class.call(reports: reports, uncertainty: uncertainty, inferred: inferred, **)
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
               helped.merge(replayed: true), helped.merge(internal: true), helped.merge(id: 'short'), helped.merge(success: 'true'), nil]
    4.times { expect(assess(reports: invalid)).to eq(assess) }
    expect(assess(reports: [missed] * 5)).to eq(assess(reports: [missed]))
    expect(assess[:reports]).to eq(0)
  end

  it 'reads the most recent bounded window and does not mutate configured limits or reports' do
    settings = { initiative_drive: { report_limit: 1 }.freeze }.freeze
    Legion::Settings.with_overlay(extensions: { agentic: { affect: settings } }) do
      expect(assess(reports: [helped.freeze, missed.freeze].freeze)).to eq(assess(reports: [missed]))
    end
    expect(assess(reports: [helped, missed])[:reports]).to eq(2)
  end

  it 'reads signed signals from the native extension settings and keeps defaults for missing keys' do
    policy = { success_signal: 0.5, failure_signal: -0.75 }.freeze
    config = { initiative_drive: policy }.freeze
    Legion::Settings.with_overlay(extensions: { agentic: { affect: config } }) do
      expect(assess(reports: [helped])).to include(prediction_error: 0.05, reason: :neutral)
      expect(assess(reports: [missed])).to include(prediction_error: -0.075, reason: :negative_surprise, clarification_bonus: 0.025)
      expect(assess).to include(clarification_bonus: 0.05)
    end
    expect(config).to eq(initiative_drive: { success_signal: 0.5, failure_signal: -0.75 })
  end

  it 'takes one snapshot per call and caps both sources of clarification without rounding up' do
    limited = { initiative_drive: { max_clarification_bonus: 0.0123459 } }
    disabled = { initiative_drive: { max_clarification_bonus: 0 } }
    expect(Legion::Extensions::Agentic::Affect).to receive(:settings).exactly(3).times.and_call_original
    Legion::Settings.with_overlay(extensions: { agentic: { affect: limited } }) do
      expect(assess).to include(clarification_bonus: 0.012345, reason: :early_imprint)
      expect(assess(reports: [missed])).to include(clarification_bonus: 0.012345, reason: :negative_surprise)
    end
    Legion::Settings.with_overlay(extensions: { agentic: { affect: disabled } }) do
      expect(assess(reports: [missed])).to include(clarification_bonus: 0.0, reason: :neutral, reports: 1, prediction_error: -0.1)
    end
  end

  it 'rejects reversed or non-finite signals and any cap outside the safe range' do
    invalid = {
      success_signal:          [-1, 0, 1.1, Float::NAN, nil, '1'],
      failure_signal:          [-1.1, 0, 0.5, -Float::INFINITY, false, '-1'],
      max_clarification_bonus: [-0.1, 0.05001, Float::INFINITY, Float::NAN, nil, '0.05']
    }
    invalid.each do |key, values|
      values.each do |value|
        Legion::Settings.with_overlay(extensions: { agentic: { affect: { initiative_drive: { key => value } } } }) do
          expect { assess }.to raise_error(ArgumentError, /initiative_drive\.#{key}/)
        end
      end
    end
  end

  it 'rejects malformed configuration even when a report is unusable' do
    [false, { initiative_drive: false }].each do |config|
      Legion::Settings.with_overlay(extensions: { agentic: { affect: config } }) do
        expect { assess(reports: nil) }.to raise_error(ArgumentError, /must be a hash/)
      end
    end
  end

  it 'uses one set of reward and drive controls for the whole replay' do
    profile = { reward: { history_limit: 0, prediction_alpha: 1, source_weights: { social_approval: 0.05 } }, motivation: { drive_alpha: 0.04 } }
    expect(Legion::Extensions::Agentic::Affect).to receive(:settings).once.and_call_original
    Legion::Settings.with_overlay(extensions: { agentic: { affect: profile } }) do
      result = assess(reports: [helped, missed])
      expect(result).to include(reports: 2, prediction_error: -0.1, clarification_bonus: 0.02, reason: :negative_surprise)
    end
  end

  it 'can disable a reward source or drive adaptation without losing report attribution' do
    [{ reward: { source_weights: { social_approval: 0 } } }, { reward: { learning_threshold: 0.8 } }, { motivation: { drive_alpha: 0 } }].each do |profile|
      Legion::Settings.with_overlay(extensions: { agentic: { affect: profile } }) do
        expect(assess(reports: [missed])).to include(reports: 1, reason: :neutral, clarification_bonus: 0.0)
      end
    end
    expect(assess(reports: [missed])[:reason]).to eq(:negative_surprise)
  end

  it 'keeps the hard replay and bonus ceilings even with aggressive learning and more retained history' do
    limit = Legion::Extensions::Agentic::Affect::INITIATIVE_REPORT_CEILING
    rows = Array.new(limit + 1) { |i| helped.merge(id: format('%064x', i)) }
    profile = { reward: { history_limit: 500 }, motivation: { drive_alpha: 1, initial_level: 0 } }
    Legion::Settings.with_overlay(extensions: { agentic: { affect: profile } }) do
      expect(assess(reports: rows)[:reports]).to eq(200)
      expect(assess[:clarification_bonus]).to eq(0.05)
      expect(assess(reports: [missed])[:clarification_bonus]).to eq(0.05)
    end
  end

  it 'rejects invalid or oversized report limits' do
    limit = Legion::Extensions::Agentic::Affect::INITIATIVE_REPORT_CEILING
    [0, limit + 1, 1.5, '10'].each do |configured|
      Legion::Settings.with_overlay(extensions: { agentic: { affect: { initiative_drive: { report_limit: configured } } } }) do
        expect { assess }.to raise_error(ArgumentError, /initiative_drive.report_limit/)
      end
    end
  end

  it 'rejects non-finite uncertainty and non-boolean inference flags' do
    expect(assess(uncertainty: Float::NAN)[:reason]).to eq(:neutral)
    expect(assess(uncertainty: Float::INFINITY)[:reason]).to eq(:neutral)
    expect(assess(inferred: 'true')[:reason]).to eq(:neutral)
  end
end
