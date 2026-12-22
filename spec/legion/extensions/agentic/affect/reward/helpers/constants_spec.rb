# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Legion::Extensions::Agentic::Affect::Reward::Helpers::Constants do
  let(:defaults) { Legion::Extensions::Agentic::Affect.default_settings[:reward] }

  describe 'REWARD_SOURCES' do
    it 'defines 8 sources' do
      expect(described_class::REWARD_SOURCES.size).to eq(8)
    end

    it 'has weights summing to 1.0' do
      total = defaults[:source_weights].values.sum
      expect(total).to be_within(0.001).of(1.0)
    end

    it 'includes prediction accuracy' do
      expect(defaults[:source_weights]).to have_key(:prediction_accuracy)
    end

    it 'includes curiosity resolved' do
      expect(defaults[:source_weights]).to have_key(:curiosity_resolved)
    end

    it 'includes goal achieved' do
      expect(defaults[:source_weights]).to have_key(:goal_achieved)
    end

    it 'is frozen' do
      expect(described_class::REWARD_SOURCES).to be_frozen
    end
  end

  describe 'average_alpha' do
    it 'is 0.15' do
      expect(defaults[:average_alpha]).to eq(0.15)
    end
  end

  describe 'prediction_alpha' do
    it 'is 0.1' do
      expect(defaults[:prediction_alpha]).to eq(0.1)
    end
  end

  describe 'learning_threshold' do
    it 'is 0.05' do
      expect(defaults[:learning_threshold]).to eq(0.05)
    end
  end

  describe 'REWARD_RANGE' do
    it 'spans -1.0 to 1.0' do
      expect(described_class::REWARD_RANGE[:min]).to eq(-1.0)
      expect(described_class::REWARD_RANGE[:max]).to eq(1.0)
    end
  end

  describe 'RPE_LEVELS' do
    it 'defines 5 levels' do
      expect(described_class::RPE_LEVELS.size).to eq(5)
    end

    it 'has descending error thresholds for the fixed labels' do
      levels = defaults[:error_cutoffs]
      expect(levels.keys).to eq(described_class::RPE_LEVELS[0...-1])
      expect(levels[:large_positive]).to be > levels[:positive]
      expect(levels[:positive]).to be > levels[:neutral]
      expect(levels[:neutral]).to be > levels[:negative]
    end
  end

  describe 'temporal_discount' do
    it 'is 0.95' do
      expect(defaults[:temporal_discount]).to eq(0.95)
    end
  end

  describe 'thresholds' do
    it 'defines anhedonia threshold' do
      expect(defaults[:anhedonia_threshold]).to eq(-0.3)
    end

    it 'defines euphoria threshold' do
      expect(defaults[:euphoria_threshold]).to eq(0.7)
    end
  end

  describe 'history_limit' do
    it 'caps at 200' do
      expect(defaults[:history_limit]).to eq(200)
    end
  end
end
