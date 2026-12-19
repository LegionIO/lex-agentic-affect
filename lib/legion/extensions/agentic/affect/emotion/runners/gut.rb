# frozen_string_literal: true

require 'legion/logging'
require 'legion/extensions/agentic/affect/helpers/emotion_settings'
require 'legion/extensions/agentic/affect/emotion/helpers/valence'
require 'legion/extensions/agentic/affect/emotion/helpers/baseline'
require 'legion/extensions/agentic/affect/emotion/helpers/momentum'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Emotion
          module Runners
            module Gut
              include Legion::Logging::Helper

              # Standalone runner hosts do not load the optional LegionIO host.
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def gut_instinct(valences:, memory_signals: [], confidence_threshold: nil, **)
                return { signal: :neutral, confidence: 0.0, basis: :insufficient_data } if valences.empty?

                policy = Legion::Extensions::Agentic::Affect::Helpers::EmotionSettings.gut(confidence_threshold: confidence_threshold)
                arousal = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.compute_arousal(valences)
                aggregate = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.aggregate(valences)
                dominant = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.dominant_dimension(aggregate)

                signal = determine_signal(aggregate: aggregate, arousal: arousal, thresholds: policy[:thresholds])
                confidence = compute_confidence(valences: valences, memory_signals: memory_signals, policy: policy)
                reliable = confidence >= policy[:confidence_threshold]

                log.debug("[emotion] gut instinct: signal=#{signal} confidence=#{confidence.round(2)} " \
                          "arousal=#{arousal.round(2)} dominant=#{dominant} reliable=#{reliable}")

                result = {
                  signal:     signal,
                  confidence: confidence,
                  arousal:    arousal,
                  dominant:   dominant,
                  aggregate:  aggregate,
                  reliable:   reliable
                }

                emotion_momentum.update(aggregate, arousal)

                result
              end

              def decay_momentum(**)
                neutral = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.new_valence
                momentum = emotion_momentum
                momentum.update(neutral, 0.0)
                stability = momentum.stability

                log.debug("[emotion] momentum decay: stability=#{stability.round(2)}")

                { decayed: true, stability: stability }
              end

              def emotional_state(**)
                momentum = emotion_momentum
                state = momentum.emotional_state
                @emotion_baseline ||= Legion::Extensions::Agentic::Affect::Emotion::Helpers::Baseline.new
                log.debug("[emotion] state query: stability=#{state[:stability]&.round(2)}")
                {
                  momentum: state,
                  baseline: @emotion_baseline.dimensions
                }
              end

              private

              def emotion_momentum
                @emotion_momentum ||= Legion::Extensions::Agentic::Affect::Emotion::Helpers::Momentum.new
              end

              def determine_signal(aggregate:, arousal:, thresholds:, **)
                if aggregate[:urgency] > thresholds[:alarm_urgency] && aggregate[:importance] > thresholds[:alarm_importance]
                  :alarm
                elsif arousal > thresholds[:heightened_arousal]
                  :heightened
                elsif aggregate[:novelty] > thresholds[:explore_novelty] && aggregate[:familiarity] < thresholds[:explore_familiarity]
                  :explore
                elsif aggregate[:importance] > thresholds[:attend_importance]
                  :attend
                elsif arousal < thresholds[:calm_arousal]
                  :calm
                else
                  :neutral
                end
              end

              def compute_confidence(valences:, memory_signals:, policy:, **)
                magnitudes = valences.map { |v| Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.magnitude(v) }
                mean_mag = magnitudes.sum / magnitudes.size
                variance = magnitudes.sum { |m| (m - mean_mag)**2 } / magnitudes.size

                consensus = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.clamp(1.0 - Math.sqrt(variance))
                evidence = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.clamp(memory_signals.size.fdiv(policy[:memory_saturation]))
                weights = policy[:confidence_weights]
                Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.clamp((consensus * weights[:consensus]) + (evidence * weights[:evidence]))
              end
            end
          end
        end
      end
    end
  end
end
