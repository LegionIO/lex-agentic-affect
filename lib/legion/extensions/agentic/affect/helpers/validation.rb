# frozen_string_literal: true

require 'legion/extensions/agentic/affect/reward/helpers/constants'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Helpers
          # Pure checks for numeric inputs. The calling operation owns its settings.
          module Validation
            module_function

            # An idle timer has no observations. When a caller supplies phase
            # results, retain only complete measurements from that tick.
            def affect_measured_tick(values:, fields: [], **)
              return {} unless affect_tick_completed?(values: values)

              values.select { |key, phase| fields.include?(key) || affect_phase_completed?(values: phase) }
            end
            private_class_method :affect_measured_tick

            # The tick's own top-level error report is the Flow breaker's input,
            # so a critical error keeps the tick usable even without measurements.
            def affect_tick_completed?(values:, **)
              return false unless values.is_a?(Hash) && values[:success] != false && values[:meaningful] != false
              return false if values[:deferred] || values[:skipped] || values[:skip]
              return false if values[:error] && !(values[:error].is_a?(Hash) && values[:error].key?(:critical))

              !values.key?(:status) || %w[completed task.completed success ok].include?(values[:status].to_s)
            end
            private_class_method :affect_tick_completed?

            # A nested phase that reported an error failed; its other values are stale.
            def affect_phase_completed?(values:, **)
              return false if values.is_a?(Hash) && values[:error]

              affect_tick_completed?(values: values)
            end
            private_class_method :affect_phase_completed?

            def affect_measurement?(value:, **)
              value.is_a?(Numeric) && value.real? && value.finite? && !value.negative?
            end

            def affect_fraction?(value:, **)
              affect_measurement?(value: value) && value <= 1
            end

            def valence!(values:, **)
              raise ArgumentError, 'emotion.valence must be a hash' unless values.is_a?(Hash)

              positive_integer!(value: values[:deadline_window_seconds], path: 'emotion.valence.deadline_window_seconds')
              positive_integer!(value: values[:familiarity_saturation], path: 'emotion.valence.familiarity_saturation')
              fraction!(value: values[:unknown_source_urgency], path: 'emotion.valence.unknown_source_urgency')
              fractions!(values: values[:source_urgency], path: 'emotion.valence.source_urgency',
                         fields: %i[firmware_violation human_direct direct_address mesh_priority scheduled partner_absence ambient])
              fractions!(values: values[:signal_defaults], path: 'emotion.valence.signal_defaults',
                         fields: %i[urgency_hint domain_weight impact_scope reversibility outcome_severity novelty_score])
              weights!(values: values[:urgency_weights], fields: %i[deadline source hint], path: 'emotion.valence.urgency_weights')
              weights!(values: values[:importance_weights], fields: %i[domain impact irreversibility severity], path: 'emotion.valence.importance_weights')
            end

            def gut!(values:, confidence_threshold:, **)
              raise ArgumentError, 'emotion.gut must be a hash' unless values.is_a?(Hash)
              unless values[:min_support].is_a?(Integer) && values[:min_support] >= 2
                raise ArgumentError, 'emotion.gut.min_support must be an integer of at least two'
              end

              positive_integer!(value: values[:memory_saturation], path: 'emotion.gut.memory_saturation')
              weights!(values: values[:confidence_weights], fields: %i[consensus evidence], path: 'emotion.gut.confidence_weights')
              fraction!(value: values[:confidence_threshold], path: 'emotion.gut.confidence_threshold')
              fraction!(value: confidence_threshold, path: 'emotion.gut.confidence_threshold') unless confidence_threshold.nil?
              thresholds = values[:thresholds]
              fractions!(values: thresholds, path: 'emotion.gut.thresholds',
                         fields: %i[alarm_urgency alarm_importance heightened_arousal explore_novelty explore_familiarity attend_importance calm_arousal])
              return if thresholds[:calm_arousal] < thresholds[:heightened_arousal]

              raise ArgumentError, 'emotion.gut calm_arousal must be below heightened_arousal'
            end

            def baseline!(values:, **)
              fractions!(values: values, fields: %i[initial_mean initial_stddev minimum_stddev alpha], path: 'emotion.baseline')
              raise ArgumentError, 'emotion.baseline.minimum_stddev must be positive' unless values[:minimum_stddev].positive?
            end

            def knowledge_vulnerability!(values:, **)
              raise ArgumentError, 'emotion.knowledge_vulnerability must be a hash' unless values.is_a?(Hash)

              fields = %i[urgency_boost domain_weight impact_scope novelty_score]
              fractions!(values: values.except(:critical_multiplier), fields: fields, path: 'emotion.knowledge_vulnerability')
              factor = values[:critical_multiplier]
              return if factor.is_a?(Numeric) && factor.real? && factor.finite? && !factor.negative?

              raise ArgumentError, 'emotion.knowledge_vulnerability.critical_multiplier must be nonnegative'
            end

            def reward!(values:, **)
              raise ArgumentError, 'reward must be a hash' unless values.is_a?(Hash)

              sources = Legion::Extensions::Agentic::Affect::Reward::Helpers::Constants::REWARD_SOURCES
              weights = values[:source_weights]
              fractions!(values: weights, fields: sources, path: 'reward.source_weights')
              raise ArgumentError, 'reward.source_weights must sum to at most one' if weights.values.sum > 1 + Float::EPSILON

              nonnegative_integer!(value: values[:history_limit], path: 'reward.history_limit')
              levels = Legion::Extensions::Agentic::Affect::Reward::Helpers::Constants::RPE_LEVELS[0...-1]
              cutoffs = values[:error_cutoffs]
              unless cutoffs.is_a?(Hash) && (cutoffs.keys - levels).empty? &&
                     levels.all? { |key| cutoffs[key].is_a?(Numeric) && cutoffs[key].real? && cutoffs[key].finite? } &&
                     levels.each_cons(2).all? { |higher, lower| cutoffs[higher] > cutoffs[lower] }
                raise ArgumentError, 'reward.error_cutoffs must be finite and descending'
              end

              %i[average_alpha prediction_alpha learning_threshold].each do |key|
                fraction!(value: values[key], path: "reward.#{key}")
              end
            end

            def positive_integer!(value:, path:, **)
              raise ArgumentError, "#{path} must be a positive integer" unless value.is_a?(Integer) && value.positive?
            end

            def nonnegative_integer!(value:, path:, **)
              raise ArgumentError, "#{path} must be a nonnegative integer" unless value.is_a?(Integer) && !value.negative?
            end

            def weights!(values:, fields:, path:, **)
              fractions!(values: values, fields: fields, path: path)
              raise ArgumentError, "#{path} must sum to one" if (values.values.sum - 1).abs > Float::EPSILON
            end

            def fractions!(values:, fields:, path:, **)
              raise ArgumentError, "#{path} must be a hash with only recognized keys" unless values.is_a?(Hash) && (values.keys - fields).empty?

              fields.each { |field| fraction!(value: values[field], path: "#{path}.#{field}") }
            end

            def fraction!(value:, path:, **)
              return if affect_fraction?(value: value)

              raise ArgumentError, "#{path} must be a finite number between 0 and 1"
            end
          end
        end
      end
    end
  end
end
