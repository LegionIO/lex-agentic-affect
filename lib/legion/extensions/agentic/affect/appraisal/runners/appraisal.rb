# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Appraisal
          module Runners
            module Appraisal
              include Legion::Logging::Helper
              extend self

              def appraise_event(event:, primary:, secondary:, domain: nil, **)
                record = engine.appraise(event: event, primary: primary, secondary: secondary, domain: domain)
                log.debug { "action=appraise_event intensity=#{record.intensity.round(3)} outcome=#{record.emotional_outcome}" }
                { success: true, appraisal: record.to_h }
              rescue StandardError => e
                raise if e.is_a?(ArgumentError) || e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: :appraise_event)
                { success: false, error: e.message }
              end

              def reappraise_event(appraisal_id:, new_primary:, new_secondary:, **)
                record = engine.reappraise(appraisal_id: appraisal_id, new_primary: new_primary,
                                           new_secondary: new_secondary)
                unless record
                  log.debug { 'action=reappraise_event status=skipped reason=appraisal_not_found' }
                  return { success: false, error: 'appraisal not found' }
                end

                log.info { "action=reappraise_event intensity=#{record.intensity.round(3)} outcome=#{record.emotional_outcome}" }
                { success: true, appraisal: record.to_h }
              rescue StandardError => e
                raise if e.is_a?(ArgumentError) || e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: :reappraise_event)
                { success: false, error: e.message }
              end

              def select_coping_strategy(appraisal_id:, coping_type:, **)
                record = engine.select_coping(appraisal_id: appraisal_id, coping_type: coping_type)
                unless record
                  log.debug { 'action=select_coping_strategy status=skipped reason=appraisal_not_found' }
                  return { success: false, error: 'appraisal not found' }
                end

                log.debug { "action=select_coping_strategy assigned=#{!record.coping_strategy.nil?}" }
                { success: true, appraisal: record.to_h }
              rescue StandardError => e
                raise if e.is_a?(ArgumentError) || e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: :select_coping_strategy)
                { success: false, error: e.message }
              end

              def add_coping_strategy(name:, coping_type:, effectiveness:, **)
                added = engine.add_coping_strategy(name: name, coping_type: coping_type, effectiveness: effectiveness)
                if added
                  log.debug { 'action=add_coping_strategy status=added' }
                else
                  log.warn { 'action=add_coping_strategy status=skipped reason=invalid_type_or_capacity' }
                end
                { success: added, name: name, coping_type: coping_type }
              rescue StandardError => e
                raise if e.is_a?(ArgumentError) || e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: :add_coping_strategy)
                { success: false, error: e.message }
              end

              def evaluate_coping(appraisal_id:, **)
                result = engine.evaluate_coping(appraisal_id: appraisal_id)
                log.debug do
                  "action=evaluate_coping assigned=#{result.key?(:coping)} resolved=#{result[:resolved]} " \
                    "effectiveness=#{result[:effectiveness]}"
                end
                { success: true }.merge(result)
              rescue StandardError => e
                raise if e.is_a?(ArgumentError) || e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: :evaluate_coping)
                { success: false, error: e.message }
              end

              def emotional_pattern(**)
                pattern = engine.emotional_pattern
                log.debug { "action=emotional_pattern categories=#{pattern.size}" }
                { success: true, pattern: pattern }
              rescue StandardError => e
                raise if e.is_a?(ArgumentError) || e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: :emotional_pattern)
                { success: false, error: e.message }
              end

              def update_appraisal(**)
                records = engine.decay_all
                log.debug { "action=update_appraisal decayed=#{records.size}" } if records.any?
                { success: true }
              rescue StandardError => e
                raise if e.is_a?(ArgumentError) || e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: :update_appraisal)
                { success: false, error: e.message }
              end

              def appraisal_stats(**)
                data = engine.to_h
                unresolved = engine.unresolved.size
                log.debug { "action=appraisal_stats appraisals=#{data[:appraisals].size} unresolved=#{unresolved}" }
                {
                  success:      true,
                  total:        data[:appraisals].size,
                  unresolved:   unresolved,
                  history_size: data[:history_size],
                  pattern:      engine.emotional_pattern
                }
              rescue StandardError => e
                raise if e.is_a?(ArgumentError) || e.is_a?(NameError) || e.is_a?(TypeError)

                handle_exception(e, level: :error, operation: :appraisal_stats)
                { success: false, error: e.message }
              end

              private

              def engine
                @engine ||= Legion::Extensions::Agentic::Affect::Appraisal::Helpers::AppraisalEngine.new
              end
            end
          end
        end
      end
    end
  end
end
