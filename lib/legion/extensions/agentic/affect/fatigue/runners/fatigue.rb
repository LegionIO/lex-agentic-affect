# frozen_string_literal: true

require 'legion/logging'
require 'legion/extensions/agentic/affect/helpers/validation'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Fatigue
          module Runners
            module Fatigue
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)
              include Legion::Extensions::Agentic::Affect::Helpers::Validation

              def update_fatigue(tick_results: {}, **)
                tick = affect_measured_tick(
                  values: tick_results, fields: %i[cognitive_load emotional_arousal mode]
                )
                readings = tick.slice(:cognitive_load, :emotional_arousal).select do |_, value|
                  affect_fraction?(value: value)
                end
                resting = tick[:mode] == :resting || !fatigue_store.model.recovery_mode.nil?
                measured = resting || !readings.empty?
                result = if measured
                           fatigue_store.update(tick_results: readings.merge(mode: tick[:mode]))
                         else
                           fatigue_store.model.to_h
                         end
                recommendation = fatigue_store.recommend_action

                if measured
                  log.debug do
                    "action=update_fatigue resting=#{resting} energy=#{result[:energy]} " \
                      "recommendation=#{recommendation}"
                  end
                elsif tick_results.is_a?(Hash) && tick_results.any?
                  log.debug { 'action=update_fatigue status=skipped reason=no_usable_measurement' }
                end

                {
                  success:            true,
                  status:             measured ? :completed : :skipped,
                  energy:             result[:energy],
                  fatigue_level:      result[:fatigue_level],
                  performance_factor: result[:performance_factor],
                  recommendation:     recommendation,
                  needs_rest:         result[:needs_rest],
                  burnout:            result[:burnout]
                }
              end

              def energy_status(**)
                model = fatigue_store.model

                log.debug { "action=energy_status energy=#{model.energy.round(3)} level=#{model.fatigue_level}" }
                {
                  energy:              model.energy.round(4),
                  fatigue_level:       model.fatigue_level,
                  performance_factor:  model.performance_factor,
                  needs_rest:          model.needs_rest?,
                  critically_fatigued: model.critically_fatigued?,
                  burnout:             model.burnout?,
                  recovery_mode:       model.recovery_mode,
                  trend:               model.trend
                }
              end

              def enter_rest(mode: :full_rest, **)
                unless Legion::Extensions::Agentic::Affect::Fatigue::Helpers::Constants::RECOVERY_MODES.include?(mode)
                  log.warn { 'action=enter_rest status=skipped reason=unknown_recovery_mode' }
                  return { success: false, error: "unknown recovery mode: #{mode}" }
                end

                fatigue_store.model.enter_recovery(mode)
                log.info { "action=enter_rest mode=#{mode} energy=#{fatigue_store.model.energy.round(3)}" }
                { success: true, mode: mode, energy: fatigue_store.model.energy.round(4) }
              end

              def exit_rest(**)
                fatigue_store.model.exit_recovery
                log.info { "action=exit_rest energy=#{fatigue_store.model.energy.round(3)}" }
                { success: true, energy: fatigue_store.model.energy.round(4), fatigue_level: fatigue_store.model.fatigue_level }
              end

              def energy_forecast(ticks: 50, **)
                result = fatigue_store.energy_forecast(ticks: ticks)
                log.debug { "action=energy_forecast ticks=#{result[:forecast].size} ticks_to_rest=#{result[:ticks_to_rest]}" }
                result
              end

              def fatigue_stats(**)
                stats  = fatigue_store.session_stats
                model  = fatigue_store.model

                log.debug { "action=fatigue_stats ticks=#{stats[:total_ticks]} burnout=#{stats[:burnout]}" }
                {
                  session:  stats,
                  history:  model.history.last(10),
                  trend:    model.trend,
                  schedule: fatigue_store.optimal_rest_schedule
                }
              end

              private

              def fatigue_store
                @fatigue_store ||= Legion::Extensions::Agentic::Affect::Fatigue::Helpers::FatigueStore.new
              end
            end
          end
        end
      end
    end
  end
end
