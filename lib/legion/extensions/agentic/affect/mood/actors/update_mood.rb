# frozen_string_literal: true

require 'legion/extensions/actors/every'
require 'legion/extensions/agentic/affect/settings'
require 'legion/extensions/agentic/affect/helpers/validation'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Mood
          module Actor
            class UpdateMood < Legion::Extensions::Actors::Every
              def runner_class
                Legion::Extensions::Agentic::Affect::Mood::Runners::Mood
              end

              def function
                :update_mood
              end

              def time
                interval = Legion::Extensions::Agentic::Affect.settings[:mood][:interval_seconds]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.positive_integer!(value: interval, path: 'mood.interval_seconds')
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
