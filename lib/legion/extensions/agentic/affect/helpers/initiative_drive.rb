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
              reward = Legion::Extensions::Agentic::Affect::Reward::Helpers::RewardSignal.new
              valid_reports(reports: reports).each do |report|
                reward.compute(social_approval: report[:success] ? 1.0 : -1.0)
              end

              pressure, reason = clarification_need(reward: reward, uncertainty: uncertainty, inferred: inferred)
              drives = Legion::Extensions::Agentic::Affect::Motivation::Helpers::DriveState.new
              baseline = drives.drive_level(:novelty)
              drives.update_drive(:novelty, pressure) if pressure.positive?
              bonus = [drives.drive_level(:novelty) - baseline, 0.0].max
              { clarification_bonus: bonus.round(6), reason: bonus.positive? ? reason : :neutral,
                reports: reward.tick_count, prediction_error: reward.last_rpe.round(6) }
            end

            def report_limit
              defaults = Legion::Extensions::Agentic::Affect.default_settings
              configured = Legion::Extensions::Agentic::Affect.settings
              options = Legion::Settings::DeepMerge.merge_defaults(defaults: defaults, settings: configured)[:initiative_drive]
              ceiling = defaults[:initiative_drive][:report_limit]
              limit = options[:report_limit] if options.is_a?(Hash)
              return limit if limit.is_a?(Integer) && limit.between?(1, ceiling)

              raise ArgumentError, "initiative_drive.report_limit must be an integer between 1 and #{ceiling}"
            end

            def valid_reports(reports:, **)
              return [] unless reports.is_a?(Array)

              valid = reports.last(report_limit).select do |row|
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
              return [0.0, :neutral] unless uncertainty.is_a?(Integer) || (uncertainty.is_a?(Float) && uncertainty.finite?)

              [uncertainty.clamp(0.0, 1.0), :early_imprint]
            end

            private_class_method :report_limit, :valid_reports, :clarification_need
          end
        end
      end
    end
  end
end
