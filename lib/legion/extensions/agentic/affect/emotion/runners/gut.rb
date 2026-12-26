# frozen_string_literal: true

require 'legion/logging'
require 'legion/extensions/agentic/affect/settings'
require 'legion/extensions/agentic/affect/helpers/validation'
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
                if valences.empty?
                  log.debug { 'action=gut_instinct status=skipped reason=no_valences' } if memory_signals.is_a?(Array) && memory_signals.any?
                  return { signal: :neutral, confidence: 0.0, basis: :insufficient_data, reliable: false,
                           support_count: 0, contradiction_count: 0 }
                end

                affect = Legion::Extensions::Agentic::Affect.settings
                raise ArgumentError, 'agentic.affect.emotion must be a hash' unless affect.is_a?(Hash) && affect[:emotion].is_a?(Hash)

                gut = affect[:emotion][:gut]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.gut!(values: gut, confidence_threshold: confidence_threshold)
                confidence_threshold = gut[:confidence_threshold] if confidence_threshold.nil?
                arousal = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.compute_arousal(valences)
                aggregate = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.aggregate(valences)
                dominant = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.dominant_dimension(aggregate)

                signal = determine_signal(aggregate: aggregate, arousal: arousal, thresholds: gut[:thresholds])
                counts = evidence_counts(memory_signals: memory_signals)
                assessment = compute_confidence(counts: counts, gut: gut)
                confidence = assessment.fetch(:confidence)
                reliable = confidence.positive? && confidence >= confidence_threshold

                emotion_momentum.update(aggregate, arousal, momentum: affect[:emotion][:momentum])

                log.debug do
                  "action=gut_instinct signal=#{signal} basis=#{assessment[:basis]} support=#{counts[:support_count]} " \
                    "contradictions=#{counts[:contradiction_count]} confidence=#{confidence.round(3)} " \
                    "threshold=#{confidence_threshold} reliable=#{reliable}"
                end
                assessment.merge(signal: signal, arousal: arousal, dominant: dominant, aggregate: aggregate, reliable: reliable)
              end

              def decay_momentum(**)
                neutral = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.new_valence
                momentum = emotion_momentum
                before = momentum.stability
                momentum.update(neutral, 0.0)
                stability = momentum.stability

                log.debug { "action=decay_momentum stability=#{stability.round(3)}" } if before.round(3) != stability.round(3)
                { decayed: true, stability: stability }
              end

              def emotional_state(**)
                momentum = emotion_momentum
                state = momentum.emotional_state
                @emotion_baseline ||= Legion::Extensions::Agentic::Affect::Emotion::Helpers::Baseline.new
                log.debug { "action=emotional_state stability=#{state[:stability].round(3)} history=#{state[:history_size]}" }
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

              # The caller owns scope and provenance. Each measured outcome can
              # vote once. Two directions for one occurrence invalidate it.
              def evidence_counts(memory_signals:, **)
                return { support_count: 0, contradiction_count: 0 } unless memory_signals.is_a?(Array)

                votes = {}
                memory_signals.each do |row|
                  next unless row.is_a?(Hash) && row.size == 2 && row.key?(:event_id) && row.key?(:direction)

                  id = row[:event_id]
                  next unless id.is_a?(String) && id.ascii_only? && !id.empty? && id.strip == id

                  direction = case row[:direction]
                              when :support, 'support' then :support
                              when :contradict, 'contradict' then :contradict
                              else next
                              end
                  votes[id] = votes.fetch(id, direction) == direction ? direction : :conflict
                end
                totals = votes.each_value.tally
                { support_count: totals.fetch(:support, 0), contradiction_count: totals.fetch(:contradict, 0) }
              end

              # Valences describe the present signal. Only independent outcomes
              # establish support. Opposing outcomes reduce both score components.
              def compute_confidence(counts:, gut:, **)
                support = counts.fetch(:support_count)
                contrary = counts.fetch(:contradiction_count)
                return { **counts, confidence: 0.0, basis: :insufficient_data } if support < gut[:min_support]

                margin = (support - contrary).fdiv(support + contrary).clamp(0.0, 1.0)
                coverage = support.fdiv(gut[:memory_saturation]).clamp(0.0, 1.0)
                weights = gut[:confidence_weights]
                confidence = margin * (weights[:consensus] + (coverage * weights[:evidence]))
                { **counts, confidence: confidence.clamp(0.0, 1.0), basis: contrary.positive? ? :conflicting_evidence : :corroborated }
              end
            end
          end
        end
      end
    end
  end
end
