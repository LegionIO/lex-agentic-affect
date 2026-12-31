# frozen_string_literal: true

require 'legion/extensions/agentic/affect/empathy/actors/decay_models'
require 'legion/extensions/agentic/affect/interoception/actors/decay'
require 'legion/extensions/agentic/affect/regulation/actors/regulate_emotion'
require 'legion/extensions/agentic/affect/somatic_marker/actors/decay'

RSpec.describe Legion::Extensions::Agentic::Affect, 'actor intervals' do
  [
    [Legion::Extensions::Agentic::Affect::Empathy::Actor::DecayModels, :empathy, :interval_seconds, 300],
    [Legion::Extensions::Agentic::Affect::Interoception::Actor::Decay, :interoception, :interval_seconds, 60],
    [Legion::Extensions::Agentic::Affect::Regulation::Actor::RegulateEmotion, :regulation, :interval_seconds, 60],
    [Legion::Extensions::Agentic::Affect::SomaticMarker::Actor::Decay, :somatic_marker, :interval_seconds, 30]
  ].each do |actor, section, key, seconds|
    it "uses #{section}.#{key} at timer startup and preserves its original default" do
      target = actor.allocate
      expect(target.time).to eq(seconds)
      settings = { agentic: { affect: { section => { key => 17 } } } }
      Legion::Settings.with_overlay(extensions: settings) { expect(target.time).to eq(17) }
      expect(target.time).to eq(seconds)
    end

    it "rejects an invalid #{section}.#{key} before scheduling work" do
      [0, -1, nil, false, '30', Float::NAN, Float::INFINITY, 0.5].each do |value|
        settings = { agentic: { affect: { section => { key => value } } } }
        Legion::Settings.with_overlay(extensions: settings) do
          expect { actor.allocate.time }.to raise_error(ArgumentError, /#{section}\.#{key}/)
        end
      end
    end
  end
end
