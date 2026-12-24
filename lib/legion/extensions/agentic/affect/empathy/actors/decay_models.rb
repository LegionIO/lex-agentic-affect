# frozen_string_literal: true

require 'legion/extensions/actors/every'
require 'legion/extensions/agentic/affect/settings'
require 'legion/extensions/agentic/affect/helpers/validation'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Empathy
          module Actor
            class DecayModels < Legion::Extensions::Actors::Every
              def runner_class
                Legion::Extensions::Agentic::Affect::Empathy::Runners::Empathy
              end

              def runner_function
                'decay_models'
              end

              def time(**)
                seconds = Legion::Extensions::Agentic::Affect.settings[:empathy][:interval_seconds]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.positive_integer!(value: seconds, path: 'empathy.interval_seconds')
                seconds
              end

              def run_now?
                false
              end

              def use_runner?
                false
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
