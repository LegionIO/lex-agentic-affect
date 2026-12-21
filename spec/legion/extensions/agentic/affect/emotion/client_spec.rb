# frozen_string_literal: true

require 'legion/extensions/agentic/affect/emotion/client'

RSpec.describe Legion::Extensions::Agentic::Affect::Emotion::Client do
  let(:client) { described_class.new }

  it 'uses configured baseline seeds and updates the existing baseline with the current adaptation rate' do
    baseline = { initial_mean: 0.25, initial_stddev: 0.1, minimum_stddev: 0.5, alpha: 0.0 }
    Legion::Settings.with_overlay(extensions: { agentic: { affect: { emotion: { baseline: baseline } } } }) do
      result = client.evaluate_valence(signal: { novelty_score: 0.5 })
      expect(result[:valence][:novelty]).to eq(0.5)
      expect(client.emotional_state[:baseline][:novelty]).to include(mean: 0.25, stddev: 0.1, count: 1)
    end
    client.evaluate_valence(signal: { novelty_score: 1 })
    expect(client.emotional_state[:baseline][:novelty][:mean]).to be > 0.25
  end

  it 'uses one active momentum history and decay rate for observations and idle ticks' do
    value = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.new_valence(urgency: 1.0)
    3.times { client.gut_instinct(valences: [value]) }
    before = client.emotional_state[:momentum][:arousal_ema]
    Legion::Settings.with_overlay(extensions: { agentic: { affect: { emotion: { momentum: { alpha: 0, history_limit: 1 } } } } }) do
      client.decay_momentum
      expect(client.emotional_state[:momentum]).to include(arousal_ema: before, history_size: 1)
    end
    Legion::Settings.with_overlay(extensions: { agentic: { affect: { emotion: { momentum: { alpha: 1, history_limit: 0 } } } } }) do
      client.gut_instinct(valences: [value])
      expect(client.emotional_state[:momentum]).to include(arousal_ema: 0.5, history_size: 0)
    end
  end

  it 'applies partial attention, absence and knowledge overrides without replacing sibling defaults' do
    emotion = { attention: { multiplier: 0 }, partner_absence: { importance_scale: 0, novelty: 0, familiarity: 0 },
                knowledge_vulnerability: { urgency_boost: 0.2, critical_multiplier: 2 } }
    Legion::Settings.with_overlay(extensions: { agentic: { affect: { emotion: emotion } } }) do
      absent = client.evaluate_partner_absence(consecutive_misses: 30)[:valence]
      expect(absent).to eq(importance: 0.4, urgency: 0.2, novelty: 0, familiarity: 0)
      expect(client.modulate_attention(base_salience: 0.2, valence: absent)[:boost]).to eq(0)
      alert = client.raise_urgency_for_knowledge_vulnerability(domains_at_risk: [:example], severity: :critical)
      expect(alert[:urgency_boost]).to eq(0.4)
      expect(client.raise_urgency_for_knowledge_vulnerability(domains_at_risk: [], urgency_boost: 0)[:urgency_boost]).to eq(0)
    end
  end

  it 'rejects invalid adaptation rates and history sizes before mutation' do
    Legion::Settings.with_overlay(extensions: { agentic: { affect: { emotion: { baseline: { minimum_stddev: 0 } } } } }) do
      expect { client.evaluate_valence(signal: {}) }.to raise_error(ArgumentError, /minimum_stddev/)
    end
    Legion::Settings.with_overlay(extensions: { agentic: { affect: { emotion: { momentum: { history_limit: -1 } } } } }) do
      expect { client.decay_momentum }.to raise_error(ArgumentError, /history_limit/)
    end
    expect(client.emotional_state[:momentum][:history_size]).to eq(0)
    expect(client.emotional_state[:baseline][:urgency][:count]).to eq(0)
  end

  it 'responds to valence runner methods' do
    expect(client).to respond_to(:evaluate_valence)
    expect(client).to respond_to(:aggregate_valences)
    expect(client).to respond_to(:modulate_attention)
    expect(client).to respond_to(:compute_arousal)
  end

  it 'responds to gut runner methods' do
    expect(client).to respond_to(:gut_instinct)
    expect(client).to respond_to(:emotional_state)
  end

  it 'tracks domain counts for familiarity' do
    client.track_domain(domain: 'work')
    client.track_domain(domain: 'work')
    client.track_domain(domain: 'personal')
    expect(client.instance_variable_get(:@domain_counts)).to include('work' => 2, 'personal' => 1)
    # Domain tracking improves familiarity scoring
    result = client.evaluate_valence(signal: {}, domain: 'work')
    expect(result[:valence][:familiarity]).to be >= 0.0
  end

  it 'round-trips a full emotional evaluation cycle' do
    # Evaluate multiple signals
    v1 = client.evaluate_valence(signal: { urgency_hint: 0.8 }, source_type: :human_direct)
    v2 = client.evaluate_valence(signal: { novelty_score: 0.9 }, source_type: :ambient)

    # Aggregate
    agg = client.aggregate_valences(valences: [v1[:valence], v2[:valence]])
    expect(agg[:count]).to eq(2)

    # Gut instinct
    gut = client.gut_instinct(valences: [v1[:valence], v2[:valence]])
    expect(gut[:signal]).to be_a(Symbol)

    # State persists
    state = client.emotional_state
    expect(state[:momentum][:history_size]).to be >= 1
  end
end
