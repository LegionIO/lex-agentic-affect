# frozen_string_literal: true

require 'legion/extensions/agentic/affect/settings'
require 'legion/extensions/agentic/affect/helpers/validation'
require 'legion/extensions/agentic/affect/motivation/helpers/constants'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Motivation
          module Helpers
            class DriveState
              attr_reader :drives

              def initialize(motivation: Legion::Extensions::Agentic::Affect.settings[:motivation], **)
                raise ArgumentError, 'motivation must be a hash' unless motivation.is_a?(Hash)

                Legion::Extensions::Agentic::Affect::Helpers::Validation.fraction!(value: motivation[:initial_level], path: 'motivation.initial_level')
                @drives = Legion::Extensions::Agentic::Affect::Motivation::Helpers::Constants::DRIVE_TYPES.to_h do |type|
                  [type, { level: motivation[:initial_level], satisfied: false, last_signal: nil }]
                end
              end

              def update_drive(type, signal, motivation: Legion::Extensions::Agentic::Affect.settings[:motivation], **)
                return unless @drives.key?(type)

                Legion::Extensions::Agentic::Affect::Helpers::Validation.fraction!(value: motivation[:drive_alpha], path: 'motivation.drive_alpha')
                threshold = motivation[:satisfaction_threshold]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.fraction!(value: threshold, path: 'motivation.satisfaction_threshold')
                clamped = signal.clamp(0.0, 1.0)
                current = @drives[type][:level]
                @drives[type][:level]       = ema(current, clamped, motivation[:drive_alpha])
                @drives[type][:satisfied]   = @drives[type][:level] >= threshold
                @drives[type][:last_signal] = Time.now.utc
              end

              def drive_level(type)
                return 0.0 unless @drives.key?(type)

                @drives[type][:level]
              end

              def satisfied?(type)
                return false unless @drives.key?(type)

                @drives[type][:satisfied]
              end

              def intrinsic_average
                levels = Legion::Extensions::Agentic::Affect::Motivation::Helpers::Constants::INTRINSIC_DRIVES.map { |d| @drives[d][:level] }
                mean(levels)
              end

              def extrinsic_average
                levels = Legion::Extensions::Agentic::Affect::Motivation::Helpers::Constants::EXTRINSIC_DRIVES.map { |d| @drives[d][:level] }
                mean(levels)
              end

              def overall_level
                all_levels = @drives.values.map { |d| d[:level] }
                mean(all_levels)
              end

              def current_mode
                motivation = Legion::Extensions::Agentic::Affect.settings[:motivation]
                %i[approach_threshold avoidance_threshold burnout_threshold].each do |key|
                  Legion::Extensions::Agentic::Affect::Helpers::Validation.fraction!(value: motivation[key], path: "motivation.#{key}")
                end
                unless motivation[:approach_threshold] > motivation[:avoidance_threshold] && motivation[:avoidance_threshold] > motivation[:burnout_threshold]
                  raise ArgumentError, 'motivation thresholds must decrease from approach to avoidance to burnout'
                end

                level = overall_level
                if level >= motivation[:approach_threshold]
                  :approach
                elsif level <= motivation[:burnout_threshold]
                  :dormant
                elsif level <= motivation[:avoidance_threshold]
                  :avoidance
                else
                  :maintenance
                end
              end

              def decay_all
                motivation = Legion::Extensions::Agentic::Affect.settings[:motivation]
                threshold = motivation[:satisfaction_threshold]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.fraction!(value: threshold, path: 'motivation.satisfaction_threshold')
                Legion::Extensions::Agentic::Affect::Helpers::Validation.fraction!(value: motivation[:decay_rate], path: 'motivation.decay_rate')
                @drives.each_key do |type|
                  current = @drives[type][:level]
                  decayed = [current - motivation[:decay_rate], 0.0].max
                  @drives[type][:level]     = decayed
                  @drives[type][:satisfied] = decayed >= threshold
                end
              end

              def amotivated?
                threshold = Legion::Extensions::Agentic::Affect.settings[:motivation][:amotivation_threshold]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.fraction!(value: threshold, path: 'motivation.amotivation_threshold')
                @drives.values.all? { |d| d[:level] < threshold }
              end

              private

              def ema(current, observed, alpha)
                (current * (1.0 - alpha)) + (observed * alpha)
              end

              def mean(values)
                return 0.0 if values.empty?

                values.sum / values.size.to_f
              end
            end
          end
        end
      end
    end
  end
end
