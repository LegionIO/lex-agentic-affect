# frozen_string_literal: true

require 'legion/logging'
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

            extend Legion::Logging::Helper

            module_function

            def call(reports:, uncertainty:, inferred:, **)
              affect = Legion::Extensions::Agentic::Affect.settings
              raise ArgumentError, 'agentic.affect must be a hash' unless affect.is_a?(Hash)

              options = affect[:initiative_drive]
              validate!(options: options)
              reward = Legion::Extensions::Agentic::Affect::Reward::Helpers::RewardSignal.new
              valid_reports(reports: reports, limit: options[:report_limit]).each do |report|
                reward.compute(social_approval: report[:success] ? options[:success_signal] : options[:failure_signal], scoring: affect[:reward])
              end

              pressure, reason = clarification_need(reward: reward, uncertainty: uncertainty, inferred: inferred, scoring: affect[:reward])
              drives = Legion::Extensions::Agentic::Affect::Motivation::Helpers::DriveState.new(motivation: affect[:motivation])
              baseline = drives.drive_level(:novelty)
              drives.update_drive(:novelty, pressure, motivation: affect[:motivation]) if pressure.positive?
              # Preserve the six-decimal score contract without rounding a configured cap upward.
              ceiling = options[:max_clarification_bonus].to_f.floor(6)
              bonus = (drives.drive_level(:novelty) - baseline).round(6).clamp(0.0, ceiling)
              decision = bonus.positive? ? reason : :neutral
              if bonus.positive? || (reports.is_a?(Array) && reports.any?)
                log.debug do
                  "action=initiative_drive reports=#{reward.tick_count} prediction_error=#{reward.last_rpe.round(6)} " \
                    "reason=#{decision} bonus=#{bonus}"
                end
              end
              { clarification_bonus: bonus, reason: decision,
                reports: reward.tick_count, prediction_error: reward.last_rpe.round(6) }
            end

            def validate!(options:, **)
              raise ArgumentError, 'initiative_drive must be a hash' unless options.is_a?(Hash)

              maximum = Legion::Extensions::Agentic::Affect::INITIATIVE_REPORT_CEILING
              limit = options[:report_limit]
              unless limit.is_a?(Integer) && limit.between?(1, maximum)
                raise ArgumentError, "initiative_drive.report_limit must be an integer between 1 and #{maximum}"
              end

              success = options[:success_signal]
              unless finite_number?(value: success) && success.positive? && success <= 1
                raise ArgumentError, 'initiative_drive.success_signal must be positive and at most 1'
              end

              failure = options[:failure_signal]
              unless finite_number?(value: failure) && failure.negative? && failure >= -1
                raise ArgumentError, 'initiative_drive.failure_signal must be negative and at least -1'
              end

              bonus = options[:max_clarification_bonus]
              cap = Legion::Extensions::Agentic::Affect::CLARIFICATION_BONUS_CEILING
              return if finite_number?(value: bonus) && bonus.between?(0, cap)

              raise ArgumentError, "initiative_drive.max_clarification_bonus must be between 0 and #{cap}"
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

            def clarification_need(reward:, uncertainty:, inferred:, scoring:, **)
              # Prediction error can favor a question after unexpected negative
              # feedback even when the imprint period has ended.
              if reward.last_rpe.negative? && reward.learning_signal?(threshold: scoring[:learning_threshold])
                weight = scoring[:source_weights][:social_approval]
                return [[-reward.last_rpe.fdiv(weight), 1.0].min, :negative_surprise] if weight.positive?
              end
              return [0.0, :neutral] unless inferred == true && reward.tick_count.zero?
              return [0.0, :neutral] unless finite_number?(value: uncertainty)

              [uncertainty.clamp(0.0, 1.0), :early_imprint]
            end

            private_class_method :validate!, :finite_number?, :valid_reports, :clarification_need
          end
        end
      end
    end
  end
end
