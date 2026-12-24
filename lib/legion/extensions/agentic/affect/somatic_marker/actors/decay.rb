# frozen_string_literal: true

require 'legion/extensions/actors/every'
require 'legion/extensions/agentic/affect/settings'
require 'legion/extensions/agentic/affect/helpers/validation'

module Legion
  module Extensions
    module Agentic
      module Affect
        module SomaticMarker
          module Actor
            class Decay < Legion::Extensions::Actors::Every
              def runner_class
                Legion::Extensions::Agentic::Affect::SomaticMarker::Runners::SomaticMarker
              end

              def runner_function
                'update_somatic_markers'
              end

              def time(**)
                seconds = Legion::Extensions::Agentic::Affect.settings[:somatic_marker][:interval_seconds]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.positive_integer!(value: seconds, path: 'somatic_marker.interval_seconds')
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
