# frozen_string_literal: true

require 'legion/logging'
require 'legion/extensions/agentic/affect/helpers/validation'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Flow
          module Runners
            module Flow
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def update_flow(tick_results: {}, **)
                tick = Legion::Extensions::Agentic::Affect::Helpers::Validation.measured_tick(values: tick_results)
                measured = measured_flow?(tick_results: tick)
                breakers = detect_flow_breakers(tick)
                if measured || breakers.any?
                  flow_detector.update(
                    challenge_input: measured ? extract_challenge(tick) : flow_detector.challenge,
                    skill_input:     measured ? extract_skill(tick) : flow_detector.skill,
                    modifiers:       extract_modifiers(tick).merge(disrupted: breakers.any?)
                  )
                end

                if measured || breakers.any?
                  log.debug do
                    "action=update_flow state=#{flow_detector.flow_state} score=#{flow_detector.flow_score.round(3)} " \
                      "breakers=#{breakers.size}"
                  end
                elsif tick_results.is_a?(Hash) && tick_results.any?
                  log.debug { 'action=update_flow status=skipped reason=no_usable_measurement' }
                end

                {
                  success:   true,
                  status:    measured || breakers.any? ? :completed : :skipped,
                  state:     flow_detector.flow_state,
                  score:     flow_detector.flow_score.round(3),
                  in_flow:   flow_detector.in_flow?,
                  deep_flow: flow_detector.deep_flow?,
                  effects:   flow_detector.flow_effects,
                  breakers:  breakers,
                  challenge: flow_detector.challenge.round(3),
                  skill:     flow_detector.skill.round(3)
                }
              end

              def flow_status(**)
                log.debug { "action=flow_status state=#{flow_detector.flow_state} score=#{flow_detector.flow_score.round(3)}" }
                flow_detector.to_h
              end

              def flow_effects(**)
                effects = flow_detector.flow_effects
                log.debug { "action=flow_effects in_flow=#{flow_detector.in_flow?} deep_flow=#{flow_detector.deep_flow?}" }
                { effects: effects, in_flow: flow_detector.in_flow?, deep_flow: flow_detector.deep_flow? }
              end

              def flow_history(limit: 20, **)
                recent = flow_detector.history.last(limit)
                log.debug { "action=flow_history count=#{recent.size}" }
                { history: recent, total: flow_detector.history.size }
              end

              def flow_stats(**)
                log.debug do
                  "action=flow_stats in_flow_ticks=#{flow_detector.total_flow_ticks} " \
                    "trend=#{flow_detector.flow_trend}"
                end
                {
                  state:                  flow_detector.flow_state,
                  score:                  flow_detector.flow_score.round(3),
                  consecutive_flow_ticks: flow_detector.consecutive_flow_ticks,
                  total_flow_ticks:       flow_detector.total_flow_ticks,
                  flow_percentage:        flow_detector.flow_percentage,
                  trend:                  flow_detector.flow_trend,
                  balance:                flow_detector.challenge_skill_balance.round(3)
                }
              end

              private

              def flow_detector
                @flow_detector ||= Legion::Extensions::Agentic::Affect::Flow::Helpers::FlowDetector.new
              end

              def measured_flow?(tick_results:, **)
                scores = [
                  tick_results.dig(:prediction_engine, :rolling_accuracy), tick_results.dig(:prediction_engine, :error_rate),
                  tick_results.dig(:action_selection, :complexity), tick_results.dig(:memory_retrieval, :avg_strength),
                  tick_results.dig(:habit, :automation_level)
                ].compact
                scores.any? && scores.all? { |value| Legion::Extensions::Agentic::Affect::Helpers::Validation.fraction?(value: value) }
              end

              def extract_challenge(tick_results)
                prediction_accuracy = tick_results.dig(:prediction_engine, :rolling_accuracy) || 0.5
                error_rate = tick_results.dig(:prediction_engine, :error_rate) || 0.5
                task_complexity = tick_results.dig(:action_selection, :complexity) || 0.5

                ((1.0 - prediction_accuracy) * 0.4) + (error_rate * 0.3) + (task_complexity * 0.3)
              end

              def extract_skill(tick_results)
                prediction_accuracy = tick_results.dig(:prediction_engine, :rolling_accuracy) || 0.5
                memory_strength = tick_results.dig(:memory_retrieval, :avg_strength) || 0.5
                habit_automation = tick_results.dig(:habit, :automation_level) || 0.5

                (prediction_accuracy * 0.4) + (memory_strength * 0.3) + (habit_automation * 0.3)
              end

              def extract_modifiers(tick_results)
                {
                  curiosity_active: (tick_results.dig(:curiosity, :intensity) || 0.0) > 0.5,
                  low_errors:       (tick_results.dig(:prediction_engine, :error_rate) || 1.0) < 0.2
                }
              end

              def detect_flow_breakers(tick_results)
                breakers = []
                check_anxiety_breaker(tick_results, breakers)
                check_simple_breakers(tick_results, breakers)
                check_conflict_breaker(tick_results, breakers)
                breakers
              end

              def check_anxiety_breaker(tick_results, breakers)
                anxiety = tick_results.dig(:emotional_evaluation, :anxiety) || 0.0
                breakers << :high_anxiety if anxiety > 0.8
              end

              def check_simple_breakers(tick_results, breakers)
                breakers << :trust_violation if tick_results.dig(:trust, :violation)
                breakers << :critical_error if tick_results.dig(:error, :critical)
                breakers << :burnout if tick_results.dig(:fatigue, :burnout)
              end

              def check_conflict_breaker(tick_results, breakers)
                conflict = tick_results.dig(:conflict, :severity)
                breakers << :conflict_escalation if conflict && conflict >= 4
              end
            end
          end
        end
      end
    end
  end
end
