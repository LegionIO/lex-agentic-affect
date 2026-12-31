# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Contagion
          module Runners
            module CognitiveContagion
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def create_meme(label:, contagion_type: :cognitive, virulence: nil, **)
                v      = virulence || Legion::Extensions::Agentic::Affect::Contagion::Helpers::Constants::DEFAULT_VIRULENCE
                result = engine.create_meme(label: label, contagion_type: contagion_type, virulence: v)

                if result.is_a?(Hash) && result[:error]
                  log.warn { "action=create_meme status=skipped reason=#{result[:error]}" }
                  return result # rubocop:disable Legion/Extension/RunnerReturnHash
                end

                log.info { "action=create_meme virulence=#{result.virulence}" }
                result.to_h
              end

              def register_agent(agent_id:, resistance: nil, **)
                r      = resistance || Legion::Extensions::Agentic::Affect::Contagion::Helpers::Constants::DEFAULT_RESISTANCE
                result = engine.register_agent(agent_id: agent_id, resistance: r)

                if result.is_a?(Hash) && result[:error]
                  log.warn { "action=register_agent status=skipped reason=#{result[:error]}" }
                  return result # rubocop:disable Legion/Extension/RunnerReturnHash
                end

                log.debug { "action=register_agent resistance=#{result[:resistance]}" }
                result
              end

              def attempt_transmission(meme_id:, source_agent_id:, target_agent_id:, **)
                result = engine.attempt_transmission(
                  meme_id:         meme_id,
                  source_agent_id: source_agent_id,
                  target_agent_id: target_agent_id
                )
                log.debug { "action=attempt_transmission transmitted=#{result[:transmitted]} reason=#{result[:reason]}" }
                result
              end

              def recover_agent(meme_id:, agent_id:, **)
                result = engine.recover_agent(meme_id: meme_id, agent_id: agent_id)
                log.debug { "action=recover_agent recovered=#{result[:recovered]} outcome=#{result[:result] || result[:reason]}" }
                result
              end

              def infect_agent(meme_id:, agent_id:, **)
                meme = engine.memes[meme_id]
                unless meme
                  log.debug { 'action=infect_agent status=skipped reason=meme_not_found' }
                  return { infected: false, reason: :meme_not_found }
                end

                result = meme.infect!(agent_id: agent_id)
                log.debug { "action=infect_agent status=#{result}" }
                { infected: result == :infected, agent_id: agent_id, meme_id: meme_id, result: result }
              end

              def immunize_agent(meme_id:, agent_id:, **)
                result = engine.immunize_agent(meme_id: meme_id, agent_id: agent_id)
                log.debug do
                  "action=immunize_agent immunized=#{result[:immunized]} " \
                    "outcome=#{result[:result] || result[:reason]}"
                end
                result
              end

              def spread_step(meme_id:, **)
                result = engine.spread_step(meme_id: meme_id)
                if result[:reason]
                  log.debug { "action=spread_step status=skipped reason=#{result[:reason]}" }
                else
                  log.debug { "action=spread_step transmissions=#{result[:transmissions]} recoveries=#{result[:recoveries]}" }
                end
                result
              end

              def epidemic_report(meme_id:, **)
                result = engine.epidemic_report(meme_id: meme_id)
                if result[:error]
                  log.debug { "action=epidemic_report status=skipped reason=#{result[:error]}" }
                else
                  log.debug { "action=epidemic_report infected=#{result[:infected]} total=#{result[:total_agents]}" }
                end
                result
              end

              def most_viral(limit: 5, **)
                results = engine.most_viral(limit: limit)
                log.debug { "action=most_viral count=#{results.size}" }
                { memes: results, count: results.size }
              end

              def agent_status(agent_id:, meme_id:, **)
                result = engine.agent_status(agent_id: agent_id, meme_id: meme_id)
                log.debug { "action=agent_status status=#{result[:status]}" }
                result
              end

              def susceptible_agents(meme_id:, **)
                agents = engine.susceptible_agents(meme_id: meme_id)
                log.debug { "action=susceptible_agents count=#{agents.size}" }
                { agents: agents, count: agents.size, meme_id: meme_id }
              end

              def contagion_status(**)
                summary = engine.to_h.slice(:meme_count, :agent_count)
                log.debug { "action=contagion_status agents=#{summary[:agent_count]} memes=#{summary[:meme_count]}" }
                summary.merge(contagion_types: Legion::Extensions::Agentic::Affect::Contagion::Helpers::Constants::CONTAGION_TYPES,
                              max_agents:      Legion::Extensions::Agentic::Affect::Contagion::Helpers::Constants::MAX_AGENTS,
                              max_memes:       Legion::Extensions::Agentic::Affect::Contagion::Helpers::Constants::MAX_MEMES)
              end

              private

              def engine
                @engine ||= Legion::Extensions::Agentic::Affect::Contagion::Helpers::ContagionEngine.new
              end
            end
          end
        end
      end
    end
  end
end
