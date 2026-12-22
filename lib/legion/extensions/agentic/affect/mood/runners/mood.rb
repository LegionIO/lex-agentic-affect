# frozen_string_literal: true

require 'legion/extensions/agentic/affect/helpers/validation'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Mood
          module Runners
            module Mood
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def update_mood(tick_results: {}, **)
                tick = Legion::Extensions::Agentic::Affect::Helpers::Validation.measured_tick(values: tick_results, fields: %i[elapsed budget])
                inputs = extract_mood_inputs(tick_results: tick)
                mood_state.update(inputs) unless inputs.empty?

                log.debug("[mood] #{mood_state.current_mood} (v=#{mood_state.valence.round(2)} " \
                          "a=#{mood_state.arousal.round(2)} e=#{mood_state.energy.round(2)})")

                {
                  success:     true,
                  status:      inputs.empty? ? :skipped : :completed,
                  mood:        mood_state.current_mood,
                  valence:     mood_state.valence,
                  arousal:     mood_state.arousal,
                  energy:      mood_state.energy,
                  stability:   mood_state.stability,
                  modulations: mood_state.modulations
                }
              end

              def current_mood(**)
                log.debug("[mood] query: #{mood_state.current_mood}")
                mood_state.to_h
              end

              def mood_modulation(parameter:, **)
                mods = mood_state.modulations
                value = mods[parameter.to_sym]

                log.debug("[mood] modulation: #{parameter}=#{value} (mood=#{mood_state.current_mood})")

                {
                  parameter:    parameter.to_sym,
                  modulation:   value || 0.0,
                  current_mood: mood_state.current_mood
                }
              end

              def mood_history(limit: 20, **)
                history = mood_state.history.last(limit)
                {
                  entries: history.map { |h| { mood: h[:mood], valence: h[:valence], arousal: h[:arousal], at: h[:at] } },
                  trend:   mood_state.mood_trend(window: limit),
                  count:   history.size
                }
              end

              def mood_stats(**)
                history = mood_state.history
                mood_counts = Hash.new(0)
                history.each { |h| mood_counts[h[:mood]] += 1 }

                dominant = mood_counts.max_by { |_, v| v }&.first

                {
                  current_mood:      mood_state.current_mood,
                  stability:         mood_state.stability,
                  duration:          mood_state.duration_in_current_mood,
                  trend:             mood_state.mood_trend,
                  dominant_mood:     dominant,
                  mood_distribution: mood_counts,
                  ticks_processed:   mood_state.tick_counter
                }
              end

              private

              def mood_state
                @mood_state ||= Legion::Extensions::Agentic::Affect::Mood::Helpers::MoodState.new
              end

              def extract_mood_inputs(tick_results:, **)
                inputs = {}
                emotion = tick_results[:emotional_evaluation]
                if emotion.is_a?(Hash)
                  inputs[:valence] = normalize_emotional_valence(emotion: emotion)
                  arousal = emotion[:arousal] || emotion[:magnitude]
                  inputs[:arousal] = arousal if Legion::Extensions::Agentic::Affect::Helpers::Validation.measured?(value: arousal)
                end

                load, budget = tick_results.values_at(:elapsed, :budget)
                if [load, budget].all? { |value| Legion::Extensions::Agentic::Affect::Helpers::Validation.measured?(value: value) } && budget.positive?
                  inputs[:energy] = (1.0 - load.fdiv(budget)).clamp(0.0, 1.0)
                end
                inputs.compact
              end

              def normalize_emotional_valence(emotion:, **)
                dims = emotion[:valence]
                dimensions = dims.values_at(:importance, :familiarity, :urgency, :novelty) if dims.is_a?(Hash)
                if dimensions&.all? { |value| Legion::Extensions::Agentic::Affect::Helpers::Validation.fraction?(value: value) }
                  positive = dims[:importance] + dims[:familiarity]
                  negative = dims[:urgency] + dims[:novelty]
                  ((positive - negative + 1.0) / 2.0).clamp(0.0, 1.0)
                elsif Legion::Extensions::Agentic::Affect::Helpers::Validation.measured?(value: emotion[:magnitude])
                  (emotion[:magnitude] + 0.5).clamp(0.0, 1.0)
                end
              end
            end
          end
        end
      end
    end
  end
end
