# frozen_string_literal: true

module Legion
  module Extensions
    module Agentic
      module Affect
        module Motivation
          module Helpers
            module Constants
              # Drive types based on Self-Determination Theory + survival/obligation
              DRIVE_TYPES = %i[autonomy competence relatedness novelty obligation survival].freeze

              # Motivation operating modes (approach/avoidance model)
              MOTIVATION_MODES = %i[approach avoidance maintenance dormant].freeze

              # Intrinsic drives (Self-Determination Theory: autonomy, competence, relatedness + novelty)
              INTRINSIC_DRIVES = %i[autonomy competence relatedness novelty].freeze

              # Extrinsic drives (external pressure: obligation, survival)
              EXTRINSIC_DRIVES = %i[obligation survival].freeze
            end
          end
        end
      end
    end
  end
end
