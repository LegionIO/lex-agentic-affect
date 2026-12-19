# frozen_string_literal: true

require 'legion/extensions/agentic/affect/settings'
require 'legion/extensions/agentic/affect/motivation/helpers/constants'
require 'legion/extensions/agentic/affect/motivation/helpers/drive_state'
require 'legion/extensions/agentic/affect/reward/helpers/constants'
require 'legion/extensions/agentic/affect/reward/helpers/reward_signal'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Helpers
          # Self supplies one topic at a time. Fresh models keep reads idempotent.
          module InitiativeDrive
            VALID_OUTCOMES = [true, false].freeze

            module_function

            def call(reports:, uncertainty:, inferred:, **)
              options = drive_settings
              reward = Legion::Extensions::Agentic::Affect::Reward::Helpers::RewardSignal.new
              valid_reports(reports: reports, limit: options[:report_limit]).each do |report|
                reward.compute(social_approval: report[:success] ? options[:success_signal] : options[:failure_signal])
              end

              pressure, reason = clarification_need(reward: reward, uncertainty: uncertainty, inferred: inferred)
              drives = Legion::Extensions::Agentic::Affect::Motivation::Helpers::DriveState.new
              baseline = drives.drive_level(:novelty)
              drives.update_drive(:novelty, pressure) if pressure.positive?
              # Preserve the six-decimal score contract without rounding a configured cap upward.
              ceiling = options[:max_clarification_bonus].to_f.floor(6)
              bonus = (drives.drive_level(:novelty) - baseline).round(6).clamp(0.0, ceiling)
              { clarification_bonus: bonus, reason: bonus.positive? ? reason : :neutral,
                reports: reward.tick_count, prediction_error: reward.last_rpe.round(6) }
            end

            def drive_settings
              defaults = Legion::Extensions::Agentic::Affect.default_settings
              configured = Legion::Extensions::Agentic::Affect.settings
              raise ArgumentError, 'agentic.affect must be a hash' unless configured.is_a?(Hash)

              options = Legion::Settings::DeepMerge.merge_defaults(defaults: defaults, settings: configured)[:initiative_drive]
              raise ArgumentError, 'initiative_drive must be a hash' unless options.is_a?(Hash)

              bounds = defaults[:initiative_drive]
              limit = options[:report_limit]
              unless limit.is_a?(Integer) && limit.between?(1, bounds[:report_limit])
                raise ArgumentError, "initiative_drive.report_limit must be an integer between 1 and #{bounds[:report_limit]}"
              end

              success = options[:success_signal]
              unless finite_number?(value: success) && success.positive? && success <= bounds[:success_signal]
                raise ArgumentError, "initiative_drive.success_signal must be positive and at most #{bounds[:success_signal]}"
              end

              failure = options[:failure_signal]
              unless finite_number?(value: failure) && failure.negative? && failure >= bounds[:failure_signal]
                raise ArgumentError, "initiative_drive.failure_signal must be negative and at least #{bounds[:failure_signal]}"
              end

              bonus = options[:max_clarification_bonus]
              unless finite_number?(value: bonus) && bonus.between?(0, bounds[:max_clarification_bonus])
                raise ArgumentError, "initiative_drive.max_clarification_bonus must be between 0 and #{bounds[:max_clarification_bonus]}"
              end

              options
            end

            def finite_number?(value:, **)
              value.is_a?(Integer) || (value.is_a?(Float) && value.finite?)
            end

            def valid_reports(reports:, limit:, **)
              return [] unless reports.is_a?(Array)

              valid = reports.last(limit).select do |row|
                row.is_a?(Hash) && row[:source] == 'human' && row[:kind] == 'benefit' &&
                  row[:id].is_a?(String) && row[:id].bytesize == 64 && row[:id].ascii_only? && row[:id].match?(/\A[0-9a-f]{64}\z/) &&
                  VALID_OUTCOMES.include?(row[:success]) && row.values_at(:replayed, :internal, :generated).none?
              end
              valid.uniq { |row| row[:id] }
            end

            def clarification_need(reward:, uncertainty:, inferred:, **)
              # Prediction error can favor a question after unexpected negative
              # feedback even when the imprint period has ended.
              if reward.last_rpe.negative? && reward.learning_signal?
                sources = Legion::Extensions::Agentic::Affect::Reward::Helpers::Constants::REWARD_SOURCES
                return [[-reward.last_rpe / sources[:social_approval][:weight], 1.0].min, :negative_surprise]
              end
              return [0.0, :neutral] unless inferred == true && reward.tick_count.zero?
              return [0.0, :neutral] unless finite_number?(value: uncertainty)

              [uncertainty.clamp(0.0, 1.0), :early_imprint]
            end

            private_class_method :drive_settings, :finite_number?, :valid_reports, :clarification_need
          end
        end
      end
    end
  end
end
