# frozen_string_literal: true

require 'legion/extensions/actors/every'
require 'legion/extensions/agentic/affect/settings'
require 'legion/extensions/agentic/affect/helpers/validation'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Resilience
          module Actor
            class UpdateResilience < Legion::Extensions::Actors::Every
              def runner_class
                Legion::Extensions::Agentic::Affect::Resilience::Runners::Resilience
              end

              def function
                :update_resilience
              end

              def time
                interval = Legion::Extensions::Agentic::Affect.settings[:resilience][:interval_seconds]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.positive_integer!(value: interval, path: 'resilience.interval_seconds')
                interval
              end

              def run_now?
                false
              end

              def use_runner?
                true
              end

              def check_subtask?
                false
              end

              def generate_task?
                false
              end
            end
          end
        end
      end
    end
  end
end
