# frozen_string_literal: true

require 'legion/extensions/agentic/affect/settings'
require 'legion/extensions/agentic/affect/helpers/validation'
require 'legion/extensions/agentic/affect/motivation/helpers/drive_state'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Motivation
          module Helpers
            class MotivationStore
              attr_reader :drive_state, :goal_motivations

              def initialize(drive_state: nil, **)
                @drive_state      = drive_state || Legion::Extensions::Agentic::Affect::Motivation::Helpers::DriveState.new
                @goal_motivations = {}
                @low_motivation_ticks = 0
              end

              def commit_goal(goal_id, drives)
                valid_drives = Array(drives).select { |d| Legion::Extensions::Agentic::Affect::Motivation::Helpers::Constants::DRIVE_TYPES.include?(d) }
                return false if valid_drives.empty?

                limit = Legion::Extensions::Agentic::Affect.settings[:motivation][:max_goals]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.positive_integer!(value: limit, path: 'motivation.max_goals')
                @goal_motivations.delete(goal_id)
                @goal_motivations.shift while @goal_motivations.size >= limit
                @goal_motivations[goal_id] = {
                  drives:       valid_drives,
                  energy:       goal_energy_for(valid_drives),
                  committed:    true,
                  committed_at: Time.now.utc
                }
                true
              end

              def release_goal(goal_id)
                @goal_motivations.delete(goal_id)
                true
              end

              def goal_energy(goal_id)
                entry = @goal_motivations[goal_id]
                return 0.0 unless entry

                entry[:energy] = goal_energy_for(entry[:drives])
                entry[:energy]
              end

              def most_motivated_goal
                return nil if @goal_motivations.empty?

                refreshed = @goal_motivations.transform_values do |entry|
                  entry.merge(energy: goal_energy_for(entry[:drives]))
                end

                best_id, best_entry = refreshed.max_by { |_, v| v[:energy] }
                return nil unless best_id

                { goal_id: best_id, energy: best_entry[:energy].round(4), drives: best_entry[:drives] }
              end

              def burnout_check
                motivation = Legion::Extensions::Agentic::Affect.settings[:motivation]
                threshold = motivation[:burnout_threshold]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.fraction!(value: threshold, path: 'motivation.burnout_threshold')
                Legion::Extensions::Agentic::Affect::Helpers::Validation.positive_integer!(value: motivation[:burnout_ticks], path: 'motivation.burnout_ticks')
                overall = @drive_state.overall_level
                if overall < threshold
                  @low_motivation_ticks += 1
                else
                  @low_motivation_ticks = 0
                end

                {
                  burnout:              @low_motivation_ticks >= motivation[:burnout_ticks],
                  low_motivation_ticks: @low_motivation_ticks,
                  overall_level:        overall.round(4)
                }
              end

              def stats
                {
                  overall_level:        @drive_state.overall_level.round(4),
                  current_mode:         @drive_state.current_mode,
                  intrinsic_average:    @drive_state.intrinsic_average.round(4),
                  extrinsic_average:    @drive_state.extrinsic_average.round(4),
                  amotivated:           @drive_state.amotivated?,
                  goal_count:           @goal_motivations.size,
                  low_motivation_ticks: @low_motivation_ticks
                }
              end

              private

              def goal_energy_for(drives)
                return 0.0 if drives.empty?

                total = drives.sum { |d| @drive_state.drive_level(d) }
                (total / drives.size.to_f).clamp(0.0, 1.0)
              end
            end
          end
        end
      end
    end
  end
end
