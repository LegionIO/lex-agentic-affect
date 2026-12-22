# frozen_string_literal: true

require 'securerandom'
require 'legion/extensions/agentic/affect/settings'
require 'legion/extensions/agentic/affect/helpers/validation'
require 'legion/extensions/agentic/affect/reappraisal/helpers/constants'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Reappraisal
          module Helpers
            class EmotionalEvent
              include Legion::Extensions::Agentic::Affect::Reappraisal::Helpers::Constants

              attr_reader :id, :content, :initial_valence, :current_valence,
                          :initial_intensity, :current_intensity, :appraisal,
                          :reappraisal_count, :created_at

              def initialize(content:, valence:, intensity:, appraisal:, **)
                @id                = SecureRandom.uuid
                @content           = content
                @initial_valence   = clamp(valence)
                @current_valence   = @initial_valence
                @initial_intensity = clamp_intensity(intensity)
                @current_intensity = @initial_intensity
                @appraisal         = appraisal
                @reappraisal_count = 0
                @created_at        = Time.now.utc
              end

              def reappraise!(strategy:, new_appraisal:, reappraisal: Legion::Extensions::Agentic::Affect.settings[:reappraisal], **)
                return 0.0 unless valid_strategy?(strategy)

                Legion::Extensions::Agentic::Affect::Helpers::Validation.fractions!(
                  values: reappraisal[:strategy_effectiveness], fields: Legion::Extensions::Agentic::Affect::Reappraisal::Helpers::Constants::STRATEGIES,
                  path: 'reappraisal.strategy_effectiveness'
                )
                %i[high_intensity_threshold difficulty_multiplier intensity_reduction].each do |key|
                  Legion::Extensions::Agentic::Affect::Helpers::Validation.fraction!(value: reappraisal[key], path: "reappraisal.#{key}")
                end
                base_effectiveness = reappraisal[:strategy_effectiveness][strategy]
                difficulty = @current_intensity > reappraisal[:high_intensity_threshold] ? reappraisal[:difficulty_multiplier] : 1.0
                effectiveness = (base_effectiveness * difficulty).round(10)

                valence_shift = effectiveness
                intensity_reduction = (effectiveness * reappraisal[:intensity_reduction]).round(10)

                old_valence   = @current_valence
                old_intensity = @current_intensity

                @current_valence   = clamp(@current_valence + valence_shift)
                @current_intensity = clamp_intensity(@current_intensity - intensity_reduction)
                @appraisal         = new_appraisal
                @reappraisal_count += 1

                ((@current_valence - old_valence).abs + (old_intensity - @current_intensity).abs).round(10)
              end

              def negative?
                threshold = Legion::Extensions::Agentic::Affect.settings[:reappraisal][:negative_valence_threshold]
                unless threshold.is_a?(Numeric) && threshold.real? && threshold.between?(-1, 0)
                  raise ArgumentError, 'reappraisal.negative_valence_threshold must be between -1 and 0'
                end

                @current_valence < threshold
              end

              def intense?
                threshold = Legion::Extensions::Agentic::Affect.settings[:reappraisal][:high_intensity_threshold]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.fraction!(value: threshold, path: 'reappraisal.high_intensity_threshold')
                @current_intensity > threshold
              end

              def regulation_amount
                valence_change   = (@current_valence - @initial_valence).abs
                intensity_change = (@initial_intensity - @current_intensity).abs
                raw = valence_change + intensity_change
                clamp_intensity(raw / 2.0)
              end

              def valence_label
                label_for(@current_valence, Legion::Extensions::Agentic::Affect::Reappraisal::Helpers::Constants::VALENCE_LABELS)
              end

              def intensity_label
                label_for(@current_intensity, Legion::Extensions::Agentic::Affect::Reappraisal::Helpers::Constants::INTENSITY_LABELS)
              end

              def to_h
                {
                  id:                @id,
                  content:           @content,
                  initial_valence:   @initial_valence.round(10),
                  current_valence:   @current_valence.round(10),
                  initial_intensity: @initial_intensity.round(10),
                  current_intensity: @current_intensity.round(10),
                  appraisal:         @appraisal,
                  reappraisal_count: @reappraisal_count,
                  negative:          negative?,
                  intense:           intense?,
                  regulation_amount: regulation_amount.round(10),
                  valence_label:     valence_label,
                  intensity_label:   intensity_label,
                  created_at:        @created_at
                }
              end
            end
          end
        end
      end
    end
  end
end
