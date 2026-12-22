# frozen_string_literal: true

require 'legion/extensions/actors/every'
require 'legion/extensions/agentic/affect/reappraisal/runners/cognitive_reappraisal'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Reappraisal
          module Actor
            class AutoRegulate < Legion::Extensions::Actors::Every
              def runner_class
                Legion::Extensions::Agentic::Affect::Reappraisal::Runners::CognitiveReappraisal
              end

              def runner_function
                'regulate_pending_events'
              end

              def time
                interval = Legion::Extensions::Agentic::Affect.settings[:reappraisal][:interval_seconds]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.positive_integer!(value: interval, path: 'reappraisal.interval_seconds')
                interval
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
