# frozen_string_literal: true

require 'legion/logging'
require 'legion/extensions/agentic/affect/settings'
require 'legion/extensions/agentic/affect/reward/helpers/reward_signal'
require 'legion/extensions/agentic/affect/reward/helpers/reward_store'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Reward
          module Runners
            module Reward
              include Legion::Logging::Helper

              # Standalone runners have no LegionIO host.
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def compute_reward(tick_results: {}, **)
                result = reward_store.process_tick(tick_results)

                log.debug("[reward] reward=#{result[:reward]} rpe=#{result[:rpe]} " \
                          "class=#{result[:rpe_class]} learning=#{result[:learning_signal]}")

                result
              end

              def reward_status(**)
                sig = reward_store.signal
                health = reward_store.health_assessment

                log.debug("[reward] status: avg=#{sig.running_average.round(3)} " \
                          "predicted=#{sig.predicted_reward.round(3)} health=#{health[:status]}")

                sig.to_h.merge(health: health)
              end

              def reward_for(domain:, **)
                report = reward_store.domain_report(domain)
                log.debug("[reward] domain=#{domain} avg=#{report[:average].round(3)} trend=#{report[:trend]}")
                report
              end

              def reward_history(limit: Legion::Extensions::Agentic::Affect.settings[:reward][:recent_limit], **)
                recent = reward_store.signal.recent_rewards(limit)
                log.debug("[reward] history: #{recent.size} entries")

                {
                  history:           recent,
                  total:             reward_store.signal.history.size,
                  discounted_return: reward_store.signal.discounted_return(limit).round(4)
                }
              end

              def domain_rewards(**)
                averages = reward_store.all_domain_averages
                log.debug("[reward] domains: #{averages.size} tracked")

                {
                  domains:      averages,
                  domain_count: averages.size,
                  best_domain:  averages.max_by { |_, v| v }&.first,
                  worst_domain: averages.min_by { |_, v| v }&.first
                }
              end

              def reward_stats(**)
                sig = reward_store.signal
                health = reward_store.health_assessment

                log.debug('[reward] stats')

                {
                  running_average:   sig.running_average.round(4),
                  predicted_reward:  sig.predicted_reward.round(4),
                  volatility:        sig.reward_volatility.round(4),
                  tick_count:        sig.tick_count,
                  health:            health,
                  domains_tracked:   sig.domain_history.keys.size,
                  history_size:      sig.history.size,
                  discounted_return: sig.discounted_return.round(4),
                  anhedonic:         sig.anhedonic?,
                  euphoric:          sig.euphoric?
                }
              end

              private

              def reward_store
                @reward_store ||= Legion::Extensions::Agentic::Affect::Reward::Helpers::RewardStore.new
              end
            end
          end
        end
      end
    end
  end
end
