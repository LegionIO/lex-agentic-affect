# frozen_string_literal: true

require 'open3'
require 'rbconfig'
require 'legion/extensions/agentic/affect/emotion/client'

RSpec.describe Legion::Extensions::Agentic::Affect::Emotion::Runners::Gut do
  let(:client) { Legion::Extensions::Agentic::Affect::Emotion::Client.new }
  let(:valence_mod) { Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence }

  describe '#gut_instinct' do
    it 'loads its baseline, valence and momentum when required without a client' do
      output, status = Open3.capture2e(RbConfig.ruby, '-Ilib', '-e', <<~RUBY)
        require 'legion/extensions/agentic/affect/emotion/runners/gut'
        runner = Object.new.extend(Legion::Extensions::Agentic::Affect::Emotion::Runners::Gut)
        value = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.new_valence(urgency: 0.5)
        abort unless runner.gut_instinct(valences: [value])[:arousal].positive?
        abort unless runner.decay_momentum[:decayed]
        state = runner.emotional_state
        abort unless state[:baseline].key?(:familiarity) && state[:momentum][:history_size] == 2
      RUBY
      expect(status).to be_success, output
    end

    it 'returns neutral for empty valences' do
      result = client.gut_instinct(valences: [])
      expect(result[:signal]).to eq(:neutral)
      expect(result[:confidence]).to eq(0.0)
    end

    it 'returns alarm for high urgency + importance' do
      v = valence_mod.new_valence(urgency: 0.9, importance: 0.9, novelty: 0.5, familiarity: 0.5)
      result = client.gut_instinct(valences: [v])
      expect(result[:signal]).to eq(:alarm)
    end

    it 'returns explore for high novelty + low familiarity' do
      v = valence_mod.new_valence(urgency: 0.2, importance: 0.2, novelty: 0.9, familiarity: 0.1)
      result = client.gut_instinct(valences: [v])
      expect(result[:signal]).to eq(:explore)
    end

    it 'returns calm for low arousal' do
      v = valence_mod.new_valence(urgency: 0.05, importance: 0.05, novelty: 0.05, familiarity: 0.05)
      result = client.gut_instinct(valences: [v])
      expect(result[:signal]).to eq(:calm)
    end

    it 'includes confidence and reliability' do
      v = valence_mod.new_valence(urgency: 0.5)
      result = client.gut_instinct(valences: [v], memory_signals: [1, 2, 3])
      expect(result).to have_key(:confidence)
      expect(result).to have_key(:reliable)
    end

    it 'uses one settings snapshot per call and lets an explicit threshold win' do
      policy = { confidence_threshold: 0.7, memory_saturation: 4, confidence_weights: { consensus: 0.2, evidence: 0.8 } }
      config = { emotion: { gut: policy.freeze }.freeze }.freeze
      expect(Legion::Extensions::Agentic::Affect).to receive(:settings).exactly(3).times.and_call_original
      Legion::Settings.with_overlay(extensions: { agentic: { affect: config } }) do
        valences = [valence_mod.new_valence(urgency: 0.5)]
        result = client.gut_instinct(valences: valences, memory_signals: [1, 2])
        expect(result[:confidence]).to be_within(0.0001).of(0.6)
        expect(result[:reliable]).to be(false)
        expect(client.gut_instinct(valences: valences, memory_signals: [1, 2], confidence_threshold: 0.5)[:reliable]).to be(true)
        expect(client.gut_instinct(valences: valences, memory_signals: Array.new(20))[:confidence]).to eq(1.0)
      end
    end

    it 'applies partial signal thresholds on the next decision without changing branch priority' do
      valences = [valence_mod.new_valence(urgency: 0.65, importance: 0.68)]
      expect(client.gut_instinct(valences: valences)[:signal]).to eq(:attend)
      thresholds = { alarm_urgency: 0.6, alarm_importance: 0.65, heightened_arousal: 0.3 }
      config = { emotion: { gut: { thresholds: thresholds } } }
      Legion::Settings.with_overlay(extensions: { agentic: { affect: config } }) do
        expect(client.gut_instinct(valences: valences)[:signal]).to eq(:alarm)
        expect(client.gut_instinct(valences: [valence_mod.new_valence(novelty: 0.9)])[:signal]).to eq(:heightened)
      end
      expect(client.gut_instinct(valences: valences)[:signal]).to eq(:attend)
    end

    it 'rejects invalid weights, thresholds and divisors before momentum changes' do
      valences = [valence_mod.new_valence(urgency: 0.5)]
      [{ memory_saturation: 0 }, { memory_saturation: 1.5 }, { confidence_threshold: Float::NAN },
       { confidence_weights: { consensus: 1, evidence: 1 } }, { confidence_weights: { consensus: -0.1, evidence: 1.1 } },
       { thresholds: { calm_arousal: 0.9 } }, { thresholds: { explore_novelty: nil } }].each do |policy|
        Legion::Settings.with_overlay(extensions: { agentic: { affect: { emotion: { gut: policy } } } }) do
          expect { client.gut_instinct(valences: valences) }.to raise_error(ArgumentError, /emotion.gut/)
        end
      end
      expect { client.gut_instinct(valences: valences, confidence_threshold: false) }.to raise_error(ArgumentError, /emotion.gut/)
      expect(client.emotional_state[:momentum][:history_size]).to be_zero
    end

    it 'increases confidence with more memory evidence' do
      v = valence_mod.new_valence(urgency: 0.5)
      low_evidence = client.gut_instinct(valences: [v], memory_signals: [])
      high_evidence = client.gut_instinct(valences: [v], memory_signals: Array.new(10, 1))
      expect(high_evidence[:confidence]).to be >= low_evidence[:confidence]
    end
  end

  describe '#emotional_state' do
    it 'returns momentum and baseline state' do
      state = client.emotional_state
      expect(state).to have_key(:momentum)
      expect(state).to have_key(:baseline)
    end
  end

  describe '#decay_momentum' do
    it 'does not generate arousal without an emotional signal' do
      3.times { client.decay_momentum }

      state = client.emotional_state[:momentum]
      expect(state[:arousal_ema]).to eq(0.0)
      expect(state[:valence_ema].values).to all(eq(0.0))
    end

    it 'reduces a low-arousal signal toward rest' do
      valence = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.new_valence(
        urgency: 0.1, importance: 0.1, novelty: 0.1, familiarity: 0.1
      )
      client.gut_instinct(valences: [valence])
      before = client.emotional_state[:momentum]
      client.decay_momentum
      after = client.emotional_state[:momentum]
      expect(after[:arousal_ema]).to be < before[:arousal_ema]
      Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence::DIMENSIONS.each do |dimension|
        expect(after[:valence_ema][dimension]).to be < before[:valence_ema][dimension]
      end
    end

    it 'returns decayed: true' do
      result = client.decay_momentum
      expect(result[:decayed]).to be true
    end

    it 'returns a Float stability value' do
      result = client.decay_momentum
      expect(result[:stability]).to be_a(Float)
    end

    it 'returns stability within [0.0, 1.0]' do
      result = client.decay_momentum
      expect(result[:stability]).to be_between(0.0, 1.0)
    end
  end
end
