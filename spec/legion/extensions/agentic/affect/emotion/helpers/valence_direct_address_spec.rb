# frozen_string_literal: true

RSpec.describe Legion::Extensions::Agentic::Affect do
  describe '.default_settings' do
    it 'includes :direct_address with urgency 0.8' do
      expect(described_class.default_settings[:emotion][:valence][:source_urgency][:direct_address]).to eq(0.8)
    end
  end
end
