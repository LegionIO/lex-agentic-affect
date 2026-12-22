# frozen_string_literal: true

require 'legion/extensions/agentic/affect/settings'
require 'legion/extensions/agentic/affect/helpers/validation'
require 'legion/extensions/agentic/affect/emotion/helpers/valence'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Emotion
          module Helpers
            class Baseline
              attr_reader :dimensions

              def initialize(adaptation: Legion::Extensions::Agentic::Affect.settings[:emotion][:baseline], **)
                Legion::Extensions::Agentic::Affect::Helpers::Validation.baseline!(values: adaptation)
                @dimensions = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence::DIMENSIONS.to_h do |dim|
                  [dim, { mean: adaptation[:initial_mean], stddev: adaptation[:initial_stddev], count: 0 }]
                end
              end

              def normalize(raw_score, dimension, minimum_stddev: Legion::Extensions::Agentic::Affect.settings[:emotion][:baseline][:minimum_stddev], **)
                baseline = @dimensions[dimension]
                return Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.clamp(raw_score) unless baseline

                normalized = (raw_score - baseline[:mean]).fdiv([baseline[:stddev], minimum_stddev].max)
                Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.clamp(normalized)
              end

              def update(dimension, raw_score, alpha: Legion::Extensions::Agentic::Affect.settings[:emotion][:baseline][:alpha], **)
                baseline = @dimensions[dimension]
                return unless baseline

                baseline[:count] += 1
                old_mean = baseline[:mean]
                baseline[:mean] = (alpha * raw_score) + ((1.0 - alpha) * old_mean)
                # Online stddev update (Welford-like with EMA)
                deviation = (raw_score - baseline[:mean]).abs
                baseline[:stddev] = (alpha * deviation) + ((1.0 - alpha) * baseline[:stddev])
              end

              def get(dimension)
                @dimensions[dimension]
              end
            end
          end
        end
      end
    end
  end
end
