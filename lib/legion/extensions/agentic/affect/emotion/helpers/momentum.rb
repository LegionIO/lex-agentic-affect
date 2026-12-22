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
            class Momentum
              attr_reader :valence_ema, :arousal_ema, :stability, :history

              def initialize
                @valence_ema = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.new_valence
                @arousal_ema = 0.0
                @stability = 1.0
                @history = []
              end

              def update(current_valence, current_arousal, momentum: Legion::Extensions::Agentic::Affect.settings[:emotion][:momentum], **)
                raise ArgumentError, 'emotion.momentum must be a hash' unless momentum.is_a?(Hash)

                alpha = momentum[:alpha]
                limit = momentum[:history_limit]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.fraction!(value: alpha, path: 'emotion.momentum.alpha')
                Legion::Extensions::Agentic::Affect::Helpers::Validation.nonnegative_integer!(value: limit, path: 'emotion.momentum.history_limit')

                previous_aggregate = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.magnitude(@valence_ema)
                current_aggregate = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.magnitude(current_valence)

                @valence_ema = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence::DIMENSIONS.to_h do |dim|
                  [dim, (alpha * current_valence[dim]) + ((1.0 - alpha) * @valence_ema[dim])]
                end

                @arousal_ema = (alpha * current_arousal) + ((1.0 - alpha) * @arousal_ema)
                @stability = Legion::Extensions::Agentic::Affect::Emotion::Helpers::Valence.clamp(1.0 - (current_aggregate - previous_aggregate).abs)

                @history << { valence: current_valence, arousal: current_arousal, timestamp: Time.now.utc }
                @history.shift(@history.size - limit) if @history.size > limit

                { valence_ema: @valence_ema, arousal_ema: @arousal_ema, stability: @stability }
              end

              def emotional_state
                {
                  valence_ema:  @valence_ema,
                  arousal_ema:  @arousal_ema,
                  stability:    @stability,
                  history_size: @history.size
                }
              end
            end
          end
        end
      end
    end
  end
end
