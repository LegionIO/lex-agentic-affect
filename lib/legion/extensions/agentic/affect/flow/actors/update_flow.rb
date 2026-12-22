# frozen_string_literal: true

require 'legion/extensions/actors/every'
require 'legion/extensions/agentic/affect/settings'
require 'legion/extensions/agentic/affect/helpers/validation'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Flow
          module Actor
            class UpdateFlow < Legion::Extensions::Actors::Every
              def runner_class
                Legion::Extensions::Agentic::Affect::Flow::Runners::Flow
              end

              def function
                :update_flow
              end

              def time
                interval = Legion::Extensions::Agentic::Affect.settings[:flow][:interval_seconds]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.positive_integer!(value: interval, path: 'flow.interval_seconds')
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
