# frozen_string_literal: true

module Legion
  module Extensions
    module Agentic
      module Affect
        module Emotion
          module Helpers
            # Validate scores before mutating the baseline, domain counts or momentum.
            module Validation
              module_function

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

              def positive_integer!(value:, path:, **)
                raise ArgumentError, "#{path} must be a positive integer" unless value.is_a?(Integer) && value.positive?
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
                return if value.is_a?(Numeric) && value.real? && value.finite? && value.between?(0, 1)

                raise ArgumentError, "#{path} must be a finite number between 0 and 1"
              end

              private_class_method :positive_integer!, :weights!, :fractions!, :fraction!
            end
          end
        end
      end
    end
  end
end
