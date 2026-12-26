# frozen_string_literal: true

RSpec.describe Legion::Extensions::Agentic::Affect::Mood::Runners::Mood do
  let(:client) { Legion::Extensions::Agentic::Affect::Mood::Client.new }

  let(:tick_results) do
    {
      emotional_evaluation: { magnitude: 0.6, arousal: 0.4 },
      elapsed:              2.0,
      budget:               5.0
    }
  end

  describe '#update_mood' do
    it 'returns mood state' do
      result = client.update_mood(tick_results: tick_results)
      expect(result).to have_key(:mood)
      expect(result).to have_key(:modulations)
    end

    it 'handles empty tick results' do
      result = client.update_mood(tick_results: {})
      expect(result[:mood]).to be_a(Symbol)
    end

    it 'cannot invent mood observations from idle timers or incomplete telemetry' do
      10.times { client.update_mood }
      [{ elapsed: 1 }, { budget: 2 }, { elapsed: -1, budget: 2 }, { elapsed: 1, budget: 0 },
       { emotional_evaluation: { status: :failed, magnitude: 1.0 } },
       { emotional_evaluation: { valence: {}, arousal: Float::NAN } }].each do |tick|
        expect(client.update_mood(tick_results: tick)).to include(status: :skipped, mood: :neutral)
      end
      expect(client.mood_stats[:ticks_processed]).to eq(0)
      expect(client.mood_history[:entries]).to be_empty
    end

    it 'uses fractional utilization with integer timing and preserves energy without a new timing sample' do
      other = Legion::Extensions::Agentic::Affect::Mood::Client.new
      10.times do
        client.update_mood(tick_results: { elapsed: 3, budget: 4 })
        other.update_mood(tick_results: { elapsed: 3.0, budget: 4.0 })
      end
      energy = client.current_mood[:energy]
      expect(energy).to be < 0.5
      expect(energy).to eq(other.current_mood[:energy])
      10.times { client.update_mood(tick_results: { emotional_evaluation: { arousal: 0.0 } }) }
      expect(client.current_mood[:energy]).to eq(energy)
      expect(client.mood_stats[:ticks_processed]).to eq(20)
    end

    it 'handles valence hash from emotion' do
      results = tick_results.merge(
        emotional_evaluation: {
          valence: { urgency: 0.2, importance: 0.6, novelty: 0.3, familiarity: 0.7 },
          arousal: 0.5
        }
      )
      result = client.update_mood(tick_results: results)
      expect(result[:mood]).to be_a(Symbol)
    end
  end

  describe '#current_mood' do
    it 'returns full mood state' do
      result = client.current_mood
      expect(result).to include(:current_mood, :valence, :arousal, :energy, :stability)
    end
  end

  describe '#mood_modulation' do
    it 'returns modulation for a parameter' do
      result = client.mood_modulation(parameter: :curiosity_boost)
      expect(result[:parameter]).to eq(:curiosity_boost)
      expect(result[:modulation]).to be_a(Numeric)
    end

    it 'returns 0.0 for unknown parameter' do
      result = client.mood_modulation(parameter: :nonexistent)
      expect(result[:modulation]).to eq(0.0)
    end
  end

  describe '#mood_history' do
    it 'returns empty history initially' do
      result = client.mood_history
      expect(result[:entries]).to be_empty
    end
  end

  describe '#mood_stats' do
    it 'returns stats summary' do
      result = client.mood_stats
      expect(result).to include(:current_mood, :stability, :trend, :ticks_processed)
    end
  end
end
