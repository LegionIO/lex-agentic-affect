# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Legion::Extensions::Agentic::Affect::Motivation::Helpers::Constants do
  describe 'DRIVE_TYPES' do
    it 'defines 6 drive types' do
      expect(described_class::DRIVE_TYPES.size).to eq(6)
    end

    it 'includes autonomy' do
      expect(described_class::DRIVE_TYPES).to include(:autonomy)
    end

    it 'includes competence' do
      expect(described_class::DRIVE_TYPES).to include(:competence)
    end

    it 'includes relatedness' do
      expect(described_class::DRIVE_TYPES).to include(:relatedness)
    end

    it 'includes novelty' do
      expect(described_class::DRIVE_TYPES).to include(:novelty)
    end

    it 'includes obligation' do
      expect(described_class::DRIVE_TYPES).to include(:obligation)
    end

    it 'includes survival' do
      expect(described_class::DRIVE_TYPES).to include(:survival)
    end

    it 'is frozen' do
      expect(described_class::DRIVE_TYPES).to be_frozen
    end
  end

  describe 'MOTIVATION_MODES' do
    it 'defines 4 modes' do
      expect(described_class::MOTIVATION_MODES).to eq(%i[approach avoidance maintenance dormant])
    end

    it 'is frozen' do
      expect(described_class::MOTIVATION_MODES).to be_frozen
    end
  end

  describe 'INTRINSIC_DRIVES' do
    it 'contains autonomy, competence, relatedness, novelty' do
      expect(described_class::INTRINSIC_DRIVES).to contain_exactly(:autonomy, :competence, :relatedness, :novelty)
    end

    it 'is a subset of DRIVE_TYPES' do
      described_class::INTRINSIC_DRIVES.each do |d|
        expect(described_class::DRIVE_TYPES).to include(d)
      end
    end
  end

  describe 'EXTRINSIC_DRIVES' do
    it 'contains obligation and survival' do
      expect(described_class::EXTRINSIC_DRIVES).to contain_exactly(:obligation, :survival)
    end

    it 'is a subset of DRIVE_TYPES' do
      described_class::EXTRINSIC_DRIVES.each do |d|
        expect(described_class::DRIVE_TYPES).to include(d)
      end
    end
  end

  describe 'intrinsic + extrinsic = all drives' do
    it 'covers all drive types without overlap' do
      all = described_class::INTRINSIC_DRIVES + described_class::EXTRINSIC_DRIVES
      expect(all.sort).to eq(described_class::DRIVE_TYPES.sort)
    end
  end

  let(:defaults) { Legion::Extensions::Agentic::Affect.default_settings[:motivation] }

  describe 'thresholds' do
    it 'approach_threshold is above avoidance_threshold' do
      expect(defaults[:approach_threshold]).to be > defaults[:avoidance_threshold]
    end

    it 'avoidance_threshold is above burnout_threshold' do
      expect(defaults[:avoidance_threshold]).to be > defaults[:burnout_threshold]
    end

    it 'amotivation_threshold is defined' do
      expect(defaults[:amotivation_threshold]).to be_a(Float)
    end

    it 'decay_rate is small and positive' do
      expect(defaults[:decay_rate]).to be > 0.0
      expect(defaults[:decay_rate]).to be < 0.1
    end

    it 'drive_alpha is a valid EMA alpha' do
      expect(defaults[:drive_alpha]).to be > 0.0
      expect(defaults[:drive_alpha]).to be < 1.0
    end
  end

  describe 'max_goals' do
    it 'is a positive integer' do
      expect(defaults[:max_goals]).to be_a(Integer)
      expect(defaults[:max_goals]).to be > 0
    end
  end
end
