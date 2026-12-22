# frozen_string_literal: true

require 'legion/extensions/agentic/affect/settings'
require 'legion/extensions/agentic/affect/helpers/validation'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Emotion
          module Helpers
            module Valence
              DIMENSIONS = %i[urgency importance novelty familiarity].freeze
              MAX_MAGNITUDE = 2.0 # Euclidean norm when all four dimensions equal one

              module_function

              def new_valence(urgency: 0.0, importance: 0.0, novelty: 0.0, familiarity: 0.0, **)
                {
                  urgency:     clamp(urgency),
                  importance:  clamp(importance),
                  novelty:     clamp(novelty),
                  familiarity: clamp(familiarity)
                }
              end

              def magnitude(valence)
                Math.sqrt(
                  (valence[:urgency]**2) +
                  (valence[:importance]**2) +
                  (valence[:novelty]**2) +
                  (valence[:familiarity]**2)
                )
              end

              def dominant_dimension(valence)
                DIMENSIONS.max_by { |d| valence[d] }
              end

              def aggregate(valences)
                return new_valence if valences.empty?

                sums = Hash.new(0.0)
                valences.each do |v|
                  DIMENSIONS.each { |d| sums[d] += v[d] }
                end
                n = valences.size.to_f
                new_valence(**DIMENSIONS.to_h { |d| [d, sums[d] / n] })
              end

              def compute_arousal(valences)
                return 0.0 if valences.empty?

                total = valences.sum { |v| magnitude(v) }
                clamp(total / (valences.size * MAX_MAGNITUDE))
              end

              def absence_importance(consecutive_misses, absence: Legion::Extensions::Agentic::Affect.settings[:emotion][:partner_absence], **)
                Legion::Extensions::Agentic::Affect::Helpers::Validation.fractions!(
                  values: absence, fields: %i[base_importance importance_scale max_importance novelty familiarity], path: 'emotion.partner_absence'
                )
                raw = absence[:base_importance] + (absence[:importance_scale] * Math.log(consecutive_misses + 1))
                clamp(raw, 0.0, absence[:max_importance])
              end

              def modulate_salience(base_salience, valence)
                attention = Legion::Extensions::Agentic::Affect.settings[:emotion][:attention]
                raise ArgumentError, 'emotion.attention must be a hash' unless attention.is_a?(Hash)

                weights = attention[:weights]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.weights!(
                  values: weights, fields: %i[urgency importance novelty], path: 'emotion.attention.weights'
                )
                Legion::Extensions::Agentic::Affect::Helpers::Validation.fraction!(value: attention[:multiplier], path: 'emotion.attention.multiplier')
                boost = ((valence[:urgency] * weights[:urgency]) + (valence[:importance] * weights[:importance]) +
                         (valence[:novelty] * weights[:novelty])) * attention[:multiplier]
                clamp(base_salience + boost)
              end

              def clamp(value, min = 0.0, max = 1.0)
                value.clamp(min, max)
              end
            end
          end
        end
      end
    end
  end
end
