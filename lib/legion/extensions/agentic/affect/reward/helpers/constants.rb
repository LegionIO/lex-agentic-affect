# frozen_string_literal: true

module Legion
  module Extensions
    module Agentic
      module Affect
        module Reward
          module Helpers
            module Constants
              # The input vocabulary is fixed. Deployments choose the weights.
              REWARD_SOURCES = %i[
                prediction_accuracy curiosity_resolved goal_achieved social_approval
                flow_state error_avoidance novelty_encounter homeostatic_balance
              ].freeze

              # Reward signal range
              REWARD_RANGE = { min: -1.0, max: 1.0 }.freeze

              # Ordered prediction error labels. The final label covers all remaining values.
              RPE_LEVELS = %i[large_positive positive neutral negative large_negative].freeze
            end
          end
        end
      end
    end
  end
end
