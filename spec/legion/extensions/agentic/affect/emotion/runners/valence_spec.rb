# frozen_string_literal: true

require 'open3'
require 'rbconfig'
require 'legion/extensions/agentic/affect/emotion/client'

RSpec.describe Legion::Extensions::Agentic::Affect::Emotion::Runners::Valence do
  let(:client) { Legion::Extensions::Agentic::Affect::Emotion::Client.new }

  describe '#evaluate_valence' do
    it 'loads the baseline when the runner is required independently of the client' do
      output, status = Open3.capture2e(RbConfig.ruby, '-Ilib', '-e', <<~RUBY)
        require 'legion/extensions/agentic/affect/emotion/runners/valence'
        runner = Object.new.extend(Legion::Extensions::Agentic::Affect::Emotion::Runners::Valence)
        result = runner.evaluate_valence(signal: {}, domain: 'fixture')
        abort unless result[:arousal].is_a?(Float) && result[:valence].key?(:familiarity)
      RUBY
      expect(status).to be_success, output
    end

    it 'returns a valence with 4 dimensions' do
      result = client.evaluate_valence(signal: { urgency_hint: 0.5 })
      expect(result[:valence].keys).to contain_exactly(:urgency, :importance, :novelty, :familiarity)
    end

    it 'returns magnitude' do
      result = client.evaluate_valence(signal: {})
      expect(result[:magnitude]).to be >= 0.0
    end

    it 'returns dominant dimension' do
      result = client.evaluate_valence(signal: { domain_weight: 0.9, impact_scope: 0.8, outcome_severity: 0.9 })
      expect(result[:dominant_dimension]).to be_a(Symbol)
    end

    it 'responds to source type urgency' do
      ambient = client.evaluate_valence(signal: {}, source_type: :ambient)
      human = client.evaluate_valence(signal: {}, source_type: :human_direct)
      expect(human[:valence][:urgency]).to be >= ambient[:valence][:urgency]
    end

    it 'responds to deadlines' do
      no_deadline = client.evaluate_valence(signal: {})
      with_deadline = client.evaluate_valence(signal: {}, deadline: Time.now.utc + 60)
      expect(with_deadline[:valence][:urgency]).to be >= no_deadline[:valence][:urgency]
    end

    it 'uses the configured source map and fallback without treating untrusted signal fields as caller identity' do
      policy = { source_urgency: { ambient: 0.675 }, unknown_source_urgency: 0.625,
                 urgency_weights: { deadline: 0, source: 1, hint: 0 } }
      config = { emotion: { valence: policy.freeze }.freeze }.freeze
      Legion::Settings.with_overlay(extensions: { agentic: { affect: config } }) do
        signal = { source_type: :human_direct, urgency_hint: 1.0, urgency_weights: { source: 0 } }
        ambient = client.evaluate_valence(signal: signal)[:valence]
        other = Legion::Extensions::Agentic::Affect::Emotion::Client.new
        unknown = other.evaluate_valence(signal: signal, source_type: :unrecognized)[:valence]
        expect(ambient[:urgency]).to be_within(0.0001).of(0.7)
        expect(unknown[:urgency]).to be_within(0.0001).of(0.5)
      end
      expect(policy[:source_urgency]).to eq(ambient: 0.675)
    end

    it 'applies the configured deadline window in seconds' do
      policy = { deadline_window_seconds: 120, urgency_weights: { deadline: 1, source: 0, hint: 0 } }
      now = Time.utc(2026, 1, 1)
      allow(Time).to receive(:now).and_return(now)
      Legion::Settings.with_overlay(extensions: { agentic: { affect: { emotion: { valence: policy } } } }) do
        result = client.evaluate_valence(signal: {}, deadline: now + 45)
        expect(result[:valence][:urgency]).to be_within(0.0001).of(0.5)
      end
    end

    it 'applies signal defaults, importance weights and domain saturation from a single snapshot' do
      policy = { signal_defaults: { domain_weight: 0.65, novelty_score: 0.68 }, familiarity_saturation: 1,
                 importance_weights: { domain: 1, impact: 0, irreversibility: 0, severity: 0 } }
      expect(Legion::Extensions::Agentic::Affect).to receive(:settings).once.and_call_original
      Legion::Settings.with_overlay(extensions: { agentic: { affect: { emotion: { valence: policy } } } }) do
        client.track_domain(domain: :ops)
        value = client.evaluate_valence(signal: {}, domain: :ops)[:valence]
        expect(value[:importance]).to be_within(0.0001).of(0.6)
        expect(value[:novelty]).to be_within(0.0001).of(0.72)
        expect(value[:familiarity]).to eq(1.0)
      end
    end

    it 'uses configured defaults for false and nil signal values' do
      policy = { signal_defaults: { novelty_score: 0.65 } }
      Legion::Settings.with_overlay(extensions: { agentic: { affect: { emotion: { valence: policy } } } }) do
        value = client.evaluate_valence(signal: { novelty_score: false, domain_weight: nil })[:valence]
        expect(value[:novelty]).to be_within(0.0001).of(0.6)
      end
    end

    it 'preserves an explicit zero over a configured signal default' do
      policy = { signal_defaults: { novelty_score: 1.0 } }
      Legion::Settings.with_overlay(extensions: { agentic: { affect: { emotion: { valence: policy } } } }) do
        expect(client.evaluate_valence(signal: { novelty_score: 0 })[:valence][:novelty]).to eq(0.0)
      end
    end

    it 'rejects unsafe inputs before recording domain familiarity or adapting the baseline' do
      [{ deadline_window_seconds: 0 }, { familiarity_saturation: -1 }, { source_urgency: { human_direct: 1.1 } },
       { unknown_source_urgency: Float::NAN }, { signal_defaults: { impact_scope: '0.3' } },
       { urgency_weights: { source: 1 } }, { importance_weights: { domain: 0.8 } },
       { source_urgency: { invented_identity: 1.0 } }, { urgency_weights: nil }].each do |policy|
        Legion::Settings.with_overlay(extensions: { agentic: { affect: { emotion: { valence: policy } } } }) do
          expect { client.evaluate_valence(signal: {}, domain: :ops) }.to raise_error(ArgumentError, /emotion.valence/)
        end
      end
      expect(client.instance_variable_get(:@domain_counts)).to be_nil
      expect(client.emotional_state[:baseline][:urgency][:count]).to be_zero
    end

    it 'initializes and updates domain counts in runner-host usage' do
      expect(client.instance_variable_get(:@domain_counts)).to be_nil
      client.evaluate_valence(signal: {}, domain: :ops)
      expect(client.instance_variable_get(:@domain_counts)[:ops]).to eq(1)
    end

    it 'measures prior domain exposure from the first repeat to saturation' do
      counts = [0, 1, 12, 100, 140]
      values = counts.map { |count| client.evaluate_valence(signal: {}, domain: 'ops', domain_count: count).dig(:valence, :familiarity) }
      expect(values).to eq([0.0, 0.01, 0.12, 1.0, 1.0])
      expect(client.evaluate_valence(signal: {}, domain_count: 12).dig(:valence, :familiarity)).to be_zero
      expect(client.instance_variable_get(:@domain_counts)).to be_nil
      expect(client.emotional_state[:baseline].values.map { |dimension| dimension[:count] }).to all(be_zero)
    end

    it 'keeps the same scoped scores after a fresh client, receiver reuse and competing domains' do
      signal = { domain: 'unrelated', domain_count: 90, novelty_score: 0.7 }
      fresh = client.evaluate_valence(signal: signal, domain: 'ops', domain_count: 0)
      expect(fresh.dig(:valence, :familiarity)).to eq(0.0)
      4.times { client.evaluate_valence(signal: signal, domain: 'ops') }
      expect(client.evaluate_valence(signal: signal, domain: 'ops', domain_count: 0)).to eq(fresh)
      expect(client.evaluate_valence(signal: signal, domain: 'other', domain_count: 0)).to eq(fresh)
      config = { emotion: { valence: { familiarity_saturation: 4 } } }
      Legion::Settings.with_overlay(extensions: { agentic: { affect: config } }) do
        expect(client.evaluate_valence(signal: signal, domain: 'ops', domain_count: 3).dig(:valence, :familiarity)).to eq(0.75)
      end
      expect(client.evaluate_valence(signal: signal, domain: 'ops').dig(:valence, :familiarity)).to eq(0.04)
    end

    it 'rejects invalid explicit counts before changing receiver state' do
      [-1, 1.5, '2', false].each do |value|
        expect { client.evaluate_valence(signal: {}, domain: 'ops', domain_count: value) }.to raise_error(ArgumentError, /domain_count/)
      end
      expect(client.instance_variable_get(:@domain_counts)).to be_nil
      expect(client.emotional_state[:baseline][:familiarity][:count]).to be_zero
    end
  end

  describe '#aggregate_valences' do
    it 'aggregates multiple valences' do
      v = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence
      valences = [
        v.new_valence(urgency: 0.8, importance: 0.2),
        v.new_valence(urgency: 0.4, importance: 0.6)
      ]
      result = client.aggregate_valences(valences: valences)
      expect(result[:aggregate][:urgency]).to be_within(0.01).of(0.6)
      expect(result[:count]).to eq(2)
    end
  end

  describe '#modulate_attention' do
    it 'boosts salience' do
      v = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.new_valence(urgency: 0.8, importance: 0.7)
      result = client.modulate_attention(base_salience: 0.5, valence: v)
      expect(result[:modulated]).to be > result[:original]
      expect(result[:boost]).to be > 0
    end
  end

  describe '#compute_arousal' do
    it 'computes arousal from valences' do
      v = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence
      valences = [v.new_valence(urgency: 0.9, importance: 0.9)]
      result = client.compute_arousal(valences: valences)
      expect(result[:arousal]).to be > 0.0
    end
  end

  describe '#raise_urgency_for_knowledge_vulnerability' do
    it 'returns a valence result with event tag' do
      result = client.raise_urgency_for_knowledge_vulnerability(domains_at_risk: %w[pki vault])
      expect(result[:event]).to eq(:knowledge_vulnerability)
      expect(result[:domains_at_risk]).to eq(%w[pki vault])
    end

    it 'includes urgency_boost in the result' do
      result = client.raise_urgency_for_knowledge_vulnerability(domains_at_risk: ['pki'])
      expect(result[:urgency_boost]).to be > 0.0
    end

    it 'raises urgency higher for critical severity than warning' do
      warning = client.raise_urgency_for_knowledge_vulnerability(
        domains_at_risk: ['pki'], severity: :warning
      )
      critical = client.raise_urgency_for_knowledge_vulnerability(
        domains_at_risk: ['pki'], severity: :critical
      )
      expect(critical[:urgency_boost]).to be > warning[:urgency_boost]
    end

    it 'returns a valence hash with all four dimensions' do
      result = client.raise_urgency_for_knowledge_vulnerability(domains_at_risk: ['dns'])
      expect(result[:valence].keys).to contain_exactly(:urgency, :importance, :novelty, :familiarity)
    end

    it 'accepts a custom urgency_boost' do
      result = client.raise_urgency_for_knowledge_vulnerability(
        domains_at_risk: ['ssh'], urgency_boost: 0.5
      )
      expect(result[:urgency_boost]).to be_within(0.01).of(0.5)
    end
  end
end
