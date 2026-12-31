# frozen_string_literal: true

require 'legion/logging'
require 'legion/extensions/agentic/affect/reappraisal/helpers/constants'
require 'legion/extensions/agentic/affect/reappraisal/helpers/emotional_event'
require 'legion/extensions/agentic/affect/reappraisal/helpers/llm_enhancer'
require 'legion/extensions/agentic/affect/reappraisal/helpers/reappraisal_engine'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Reappraisal
          module Runners
            module CognitiveReappraisal
              include Legion::Logging::Helper

              # Standalone runners have no LegionIO host.
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def register_event(content:, valence:, intensity:, appraisal:, engine: nil, **)
                eng = engine || reappraisal_engine
                event = eng.register_event(content: content, valence: valence, intensity: intensity, appraisal: appraisal)

                log.debug do
                  "action=register_event valence=#{event.initial_valence.round(3)} " \
                    "intensity=#{event.initial_intensity.round(3)}"
                end
                {
                  success:   true,
                  event_id:  event.id,
                  valence:   event.initial_valence.round(10),
                  intensity: event.initial_intensity.round(10),
                  negative:  event.negative?,
                  intense:   event.intense?
                }
              end

              def reappraise_event(event_id:, strategy:, new_appraisal:, engine: nil, **)
                unless Legion::Extensions::Agentic::Affect::Reappraisal::Helpers::Constants.valid_strategy?(strategy)
                  log.warn { 'action=reappraise_event status=skipped reason=invalid_strategy' }
                  return { success: false, reason: :invalid_strategy, valid_strategies: Legion::Extensions::Agentic::Affect::Reappraisal::Helpers::Constants::STRATEGIES }
                end

                eng = engine || reappraisal_engine
                appraisal = llm_appraisal_for(event: eng.events[event_id], strategy: strategy) || new_appraisal
                result = eng.reappraise(event_id: event_id, strategy: strategy, new_appraisal: appraisal)

                if result[:success]
                  log.info { "action=reappraise_event strategy=#{result[:strategy]} change=#{result[:change].round(3)}" }
                else
                  log.debug { "action=reappraise_event status=skipped reason=#{result[:reason]}" }
                end

                result
              end

              def auto_reappraise_event(event_id:, engine: nil, **)
                eng   = engine || reappraisal_engine
                event = eng.events[event_id]
                unless event
                  log.debug { 'action=auto_reappraise_event status=skipped reason=event_not_found' }
                  return { success: false, reason: :event_not_found }
                end

                strategy  = select_strategy_for(event: event)
                appraisal = llm_appraisal_for(event: event, strategy: strategy) ||
                            Legion::Extensions::Agentic::Affect::Reappraisal::Helpers::ReappraisalEngine.mechanical_appraisal(strategy, event.current_valence)
                result    = eng.reappraise(event_id: event_id, strategy: strategy, new_appraisal: appraisal)

                if result[:success]
                  log.info { "action=auto_reappraise_event strategy=#{result[:strategy]} change=#{result[:change].round(3)}" }
                else
                  log.debug { "action=auto_reappraise_event status=skipped reason=#{result[:reason]}" }
                end

                result
              end

              def negative_events(engine: nil, **)
                eng    = engine || reappraisal_engine
                events = eng.negative_events
                log.debug { "action=negative_events count=#{events.size}" }
                { events: events.map(&:to_h), count: events.size }
              end

              def intense_events(engine: nil, **)
                eng    = engine || reappraisal_engine
                events = eng.intense_events
                log.debug { "action=intense_events count=#{events.size}" }
                { events: events.map(&:to_h), count: events.size }
              end

              def most_regulated_events(limit: Legion::Extensions::Agentic::Affect.settings[:reappraisal][:most_regulated_limit], engine: nil, **)
                eng    = engine || reappraisal_engine
                events = eng.most_regulated(limit: limit)
                log.debug { "action=most_regulated_events count=#{events.size}" }
                { events: events.map(&:to_h), count: events.size }
              end

              def reappraisal_status(engine: nil, **)
                eng = engine || reappraisal_engine
                log.debug { "action=reappraisal_status events=#{eng.events.size} reappraisals=#{eng.reappraisal_log.size}" }
                {
                  overall_regulation_ability: eng.overall_regulation_ability,
                  average_regulation:         eng.average_regulation,
                  total_events:               eng.events.size,
                  total_reappraisals:         eng.reappraisal_log.size,
                  strategy_effectiveness:     eng.strategy_effectiveness
                }
              end

              def reappraisal_report(engine: nil, **)
                eng = engine || reappraisal_engine
                report = eng.reappraisal_report
                log.debug do
                  "action=reappraisal_report events=#{report[:total_events]} " \
                    "reappraisals=#{report[:total_reappraisals]}"
                end
                { success: true, report: report }
              end

              def regulate_pending_events(engine: nil, **)
                eng       = engine || reappraisal_engine
                events    = eng.events.values
                checked   = events.size
                attempted = 0
                regulated = 0
                event_ids = []

                events.each do |event|
                  next unless event.negative? && event.reappraisal_count.zero?

                  attempted += 1
                  result = eng.auto_reappraise(event_id: event.id)
                  next unless result[:success]

                  regulated += 1
                  event_ids << event.id
                end

                log.info { "action=regulate_pending_events checked=#{checked} attempted=#{attempted} regulated=#{regulated}" } if attempted.positive?
                { checked: checked, regulated: regulated, event_ids: event_ids }
              end

              private

              def reappraisal_engine
                @reappraisal_engine ||= Legion::Extensions::Agentic::Affect::Reappraisal::Helpers::ReappraisalEngine.new
              end

              def llm_appraisal_for(event:, strategy:, **)
                return unless event

                result = Legion::Extensions::Agentic::Affect::Reappraisal::Helpers::LlmEnhancer.generate_reappraisal(
                  event_content:     event.content,
                  initial_appraisal: event.appraisal,
                  strategy:          strategy,
                  valence:           event.current_valence,
                  intensity:         event.current_intensity
                )
                result&.fetch(:new_appraisal, nil)
              end

              def select_strategy_for(event:, **)
                if event.negative? && event.intense?
                  :distancing
                elsif event.negative?
                  :reinterpretation
                elsif event.intense?
                  :temporal_distancing
                else
                  :benefit_finding
                end
              end
            end
          end
        end
      end
    end
  end
end
