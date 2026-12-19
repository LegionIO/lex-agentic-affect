# frozen_string_literal: true

require 'legion/extensions/agentic/affect/settings'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Helpers
          # Each runner validates one snapshot before it updates the baseline or momentum.
          module EmotionSettings
            def self.valence(**)
              snapshot(section: :valence)
            end

            def self.gut(confidence_threshold: nil, **)
              options = snapshot(section: :gut)
              thresholds = options[:thresholds]
              unless thresholds[:calm_arousal] < thresholds[:heightened_arousal]
                raise ArgumentError, 'emotion.gut calm_arousal must be below heightened_arousal'
              end

              return options if confidence_threshold.nil?

              fraction!(value: confidence_threshold, path: 'emotion.gut.confidence_threshold')
              options.merge(confidence_threshold: confidence_threshold)
            end

            def self.snapshot(section:, **)
              configured = Legion::Extensions::Agentic::Affect.settings
              raise ArgumentError, 'agentic.affect must be a hash' unless configured.is_a?(Hash)

              defaults = Legion::Extensions::Agentic::Affect.default_settings[:emotion][section]
              merged = Legion::Settings::DeepMerge.merge_defaults(defaults: { emotion: { section => defaults } }, settings: configured)
              raise ArgumentError, 'emotion must be a hash' unless merged[:emotion].is_a?(Hash)

              options = merged[:emotion][section]
              raise ArgumentError, "emotion.#{section} must be a hash" unless options.is_a?(Hash)

              defaults.each do |key, default|
                value = options[key]
                path = "emotion.#{section}.#{key}"
                case default
                when Hash
                  fractions!(values: value, fields: default.keys, path: path)
                  next unless %i[urgency_weights importance_weights confidence_weights].include?(key)

                  raise ArgumentError, "#{path} must sum to one" if (value.values.sum - 1).abs > Float::EPSILON
                when Integer
                  raise ArgumentError, "#{path} must be a positive integer" unless value.is_a?(Integer) && value.positive?
                else
                  fraction!(value: value, path: path)
                end
              end
              options
            end

            def self.fractions!(values:, fields:, path:, **)
              raise ArgumentError, "#{path} must be a hash with only recognized keys" unless values.is_a?(Hash) && (values.keys - fields).empty?

              fields.each { |field| fraction!(value: values[field], path: "#{path}.#{field}") }
            end

            def self.fraction!(value:, path:, **)
              return if value.is_a?(Numeric) && value.real? && value.finite? && value.between?(0, 1)

              raise ArgumentError, "#{path} must be a finite number between 0 and 1"
            end

            private_class_method :snapshot, :fractions!, :fraction!
          end
        end
      end
    end
  end
end
