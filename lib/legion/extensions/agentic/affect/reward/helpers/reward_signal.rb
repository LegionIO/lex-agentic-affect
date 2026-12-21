# frozen_string_literal: true

require 'legion/extensions/agentic/affect/settings'
require 'legion/extensions/agentic/affect/helpers/validation'
require 'legion/extensions/agentic/affect/reward/helpers/constants'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Reward
          module Helpers
            class RewardSignal
              attr_reader :running_average, :predicted_reward, :last_rpe,
                          :history, :domain_history, :tick_count

              def initialize
                @running_average = 0.0
                @predicted_reward = 0.0
                @last_rpe = 0.0
                @history = []
                @domain_history = {}
                @tick_count = 0
              end

              # Accept the original positional signal hash and standalone keyword signals.
              def compute(source_signals = nil, scoring: Legion::Extensions::Agentic::Affect.settings[:reward], **signals)
                source_signals = signals if source_signals.nil?
                Legion::Extensions::Agentic::Affect::Helpers::Validation.reward!(values: scoring)
                raw_reward = weighted_sum(signals: source_signals, weights: scoring[:source_weights])
                range = Legion::Extensions::Agentic::Affect::Reward::Helpers::Constants::REWARD_RANGE
                reward = raw_reward.clamp(range[:min], range[:max])
                @tick_count += 1
                @last_rpe = reward - @predicted_reward
                @running_average = ema(@running_average, reward, scoring[:average_alpha])
                @predicted_reward = ema(@predicted_reward, reward, scoring[:prediction_alpha])

                record(reward: reward, sources: source_signals, limit: scoring[:history_limit])

                {
                  reward:           reward.round(4),
                  rpe:              @last_rpe.round(4),
                  rpe_class:        classify_rpe(error: @last_rpe, cutoffs: scoring[:error_cutoffs]),
                  running_average:  @running_average.round(4),
                  predicted_reward: @predicted_reward.round(4),
                  sources:          source_signals,
                  learning_signal:  learning_signal?(threshold: scoring[:learning_threshold])
                }
              end

              def record_domain_reward(domain, reward)
                limit = Legion::Extensions::Agentic::Affect.settings[:reward][:domain_history_limit]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.nonnegative_integer!(value: limit, path: 'reward.domain_history_limit')
                if limit.zero?
                  @domain_history.delete(domain)
                  return
                end

                @domain_history[domain] ||= []
                @domain_history[domain] << { reward: reward, at: Time.now.utc }
                excess = @domain_history[domain].size - limit
                @domain_history[domain].shift(excess) if excess.positive?
              end

              def domain_average(domain)
                entries = @domain_history[domain]
                return 0.0 if entries.nil? || entries.empty?

                entries.sum { |e| e[:reward] } / entries.size.to_f
              end

              def domain_trend(domain)
                scoring = Legion::Extensions::Agentic::Affect.settings[:reward]
                minimum = scoring[:trend_minimum]
                window = scoring[:momentum_window]
                threshold = scoring[:trend_threshold]
                raise ArgumentError, 'reward.trend_minimum must be at least two' unless minimum.is_a?(Integer) && minimum >= 2
                raise ArgumentError, 'reward.momentum_window must be at least two' unless window.is_a?(Integer) && window >= 2

                Legion::Extensions::Agentic::Affect::Helpers::Validation.fraction!(value: threshold, path: 'reward.trend_threshold')
                entries = @domain_history[domain]
                return :no_data if entries.nil? || entries.size < minimum

                recent = entries.last(window)
                values = recent.map { |e| e[:reward] }
                first_half = values[0...(values.size / 2)]
                second_half = values[(values.size / 2)..]
                diff = mean(second_half) - mean(first_half)

                if diff > threshold
                  :improving
                elsif diff < -threshold
                  :declining
                else
                  :stable
                end
              end

              def anhedonic?
                @running_average < Legion::Extensions::Agentic::Affect.settings[:reward][:anhedonia_threshold]
              end

              def euphoric?
                @running_average > Legion::Extensions::Agentic::Affect.settings[:reward][:euphoria_threshold]
              end

              def learning_signal?(threshold: Legion::Extensions::Agentic::Affect.settings[:reward][:learning_threshold], **)
                @last_rpe.abs >= threshold
              end

              def recent_rewards(limit = Legion::Extensions::Agentic::Affect.settings[:reward][:recent_limit])
                Legion::Extensions::Agentic::Affect::Helpers::Validation.nonnegative_integer!(value: limit, path: 'reward.recent_limit')
                @history.last(limit)
              end

              def discounted_return(window = nil)
                entries = window ? @history.last(window) : @history
                return 0.0 if entries.empty?

                discount = Legion::Extensions::Agentic::Affect.settings[:reward][:temporal_discount]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.fraction!(value: discount, path: 'reward.temporal_discount')
                total = 0.0
                entries.reverse_each.with_index do |entry, idx|
                  total += entry[:reward] * (discount**idx)
                end
                total
              end

              def reward_volatility
                scoring = Legion::Extensions::Agentic::Affect.settings[:reward]
                minimum = scoring[:volatility_minimum]
                raise ArgumentError, 'reward.volatility_minimum must be at least two' unless minimum.is_a?(Integer) && minimum >= 2
                return 0.0 if @history.size < minimum

                window = scoring[:momentum_window]
                raise ArgumentError, 'reward.momentum_window must be at least two' unless window.is_a?(Integer) && window >= 2

                recent = @history.last(window).map { |h| h[:reward] }
                avg = mean(recent)
                variance = recent.sum { |r| (r - avg)**2 } / recent.size.to_f
                Math.sqrt(variance)
              end

              def to_h
                {
                  running_average:  @running_average.round(4),
                  predicted_reward: @predicted_reward.round(4),
                  last_rpe:         @last_rpe.round(4),
                  rpe_class:        classify_rpe(error: @last_rpe, cutoffs: Legion::Extensions::Agentic::Affect.settings[:reward][:error_cutoffs]),
                  tick_count:       @tick_count,
                  learning_signal:  learning_signal?,
                  anhedonic:        anhedonic?,
                  euphoric:         euphoric?,
                  volatility:       reward_volatility.round(4),
                  domains_tracked:  @domain_history.keys.size,
                  history_size:     @history.size
                }
              end

              private

              def weighted_sum(signals:, weights:, **)
                total = 0.0
                Legion::Extensions::Agentic::Affect::Reward::Helpers::Constants::REWARD_SOURCES.each do |source|
                  value = signals[source] || 0.0
                  total += value * weights[source]
                end
                total
              end

              def classify_rpe(error:, cutoffs:, **)
                levels = Legion::Extensions::Agentic::Affect::Reward::Helpers::Constants::RPE_LEVELS
                levels.find { |label| label == levels.last || error >= cutoffs[label] }
              end

              def ema(current, observed, alpha)
                (current * (1.0 - alpha)) + (observed * alpha)
              end

              def mean(values)
                return 0.0 if values.empty?

                values.sum / values.size.to_f
              end

              def record(reward:, sources:, limit:, **)
                @history << {
                  reward:  reward,
                  rpe:     @last_rpe,
                  sources: sources,
                  at:      Time.now.utc
                }
                @history.shift(@history.size - limit) if @history.size > limit
              end
            end
          end
        end
      end
    end
  end
end
