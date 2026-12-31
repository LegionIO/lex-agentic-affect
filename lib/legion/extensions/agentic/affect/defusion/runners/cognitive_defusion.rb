# frozen_string_literal: true

require 'legion/logging'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Defusion
          module Runners
            module CognitiveDefusion
              include Legion::Logging::Helper
              include Legion::Extensions::Helpers::Lex if Legion::Extensions.const_defined?(:Helpers, false) &&
                                                          Legion::Extensions::Helpers.const_defined?(:Lex, false)

              def register_thought(content:, thought_type:, belief_strength: 0.5, engine: nil, **)
                eng    = engine || defusion_engine
                result = eng.register_thought(content: content, thought_type: thought_type, belief_strength: belief_strength)
                if result[:error]
                  log.warn { "action=register_thought status=skipped reason=#{result[:error]}" }
                  return { success: false, **result }
                end

                log.debug { "action=register_thought belief=#{belief_strength.round(3)}" }
                { success: true, **result }
              end

              def apply_defusion(thought_id:, technique:, engine: nil, **)
                eng    = engine || defusion_engine
                result = eng.apply_defusion(thought_id: thought_id, technique: technique)
                if result[:error]
                  log.debug { "action=apply_defusion status=skipped reason=#{result[:error]}" }
                  return { success: false, **result }
                end

                log.debug { "action=apply_defusion reduction=#{result[:reduction]&.round(4)} fusion=#{result[:after]&.round(4)}" }
                result
              end

              def apply_all_techniques(thought_id:, engine: nil, **)
                eng    = engine || defusion_engine
                result = eng.apply_all_techniques(thought_id: thought_id)
                if result[:error]
                  log.debug { "action=apply_all_techniques status=skipped reason=#{result[:error]}" }
                  return { success: false, **result }
                end

                log.debug do
                  "action=apply_all_techniques applied=#{result[:total_applied]} " \
                    "final_fusion=#{result[:final_fusion]&.round(4)}"
                end
                { success: true, **result }
              end

              def visit_thought(thought_id:, engine: nil, **)
                eng    = engine || defusion_engine
                result = eng.visit_thought(thought_id: thought_id)
                if result[:error]
                  log.debug { "action=visit_thought status=skipped reason=#{result[:error]}" }
                  return { success: false, **result }
                end

                log.debug { "action=visit_thought count=#{result[:visit_count]} ruminating=#{result[:ruminating]}" }
                { success: true, **result }
              end

              def fuse_thought(thought_id:, engine: nil, **)
                eng = engine || defusion_engine
                thought = eng.thoughts[thought_id]
                unless thought
                  log.debug { 'action=fuse_thought status=skipped reason=thought_not_found' }
                  return { success: false, error: :thought_not_found }
                end

                result = thought.fuse!
                log.debug { "action=fuse_thought before=#{result[:before].round(4)} after=#{result[:after].round(4)}" }
                { success: true, thought_id: thought_id, before: result[:before], after: result[:after], enmeshed: thought.enmeshed? }
              end

              def enmeshed_thoughts(engine: nil, **)
                eng      = engine || defusion_engine
                thoughts = eng.enmeshed_thoughts.map(&:to_h)
                log.debug { "action=enmeshed_thoughts count=#{thoughts.size}" }
                { success: true, count: thoughts.size, thoughts: thoughts }
              end

              def defused_thoughts(engine: nil, **)
                eng      = engine || defusion_engine
                thoughts = eng.defused_thoughts.map(&:to_h)
                log.debug { "action=defused_thoughts count=#{thoughts.size}" }
                { success: true, count: thoughts.size, thoughts: thoughts }
              end

              def ruminating_thoughts(engine: nil, **)
                eng      = engine || defusion_engine
                thoughts = eng.ruminating_thoughts.map(&:to_h)
                log.debug { "action=ruminating_thoughts count=#{thoughts.size}" }
                { success: true, count: thoughts.size, thoughts: thoughts }
              end

              def most_fused(limit: 5, engine: nil, **)
                eng      = engine || defusion_engine
                thoughts = eng.most_fused(limit: limit).map(&:to_h)
                log.debug { "action=most_fused count=#{thoughts.size}" }
                { success: true, count: thoughts.size, thoughts: thoughts }
              end

              def recommend_technique(thought_id:, engine: nil, **)
                eng    = engine || defusion_engine
                result = eng.recommend_technique(thought_id: thought_id)
                if result[:error]
                  log.debug { "action=recommend_technique status=skipped reason=#{result[:error]}" }
                  return { success: false, **result }
                end

                log.debug { "action=recommend_technique technique=#{result[:technique]}" }
                { success: true, **result }
              end

              def defusion_report(engine: nil, **)
                eng    = engine || defusion_engine
                report = eng.defusion_report
                log.debug do
                  "action=defusion_report thoughts=#{report[:total_thoughts]} enmeshed=#{report[:enmeshed_count]} " \
                    "average=#{report[:average_fusion].round(4)}"
                end
                { success: true, **report }
              end

              def defusion_state(engine: nil, **)
                eng = engine || defusion_engine
                state = eng.to_h
                log.debug { "action=defusion_state thoughts=#{state[:thoughts].size} attempts=#{state[:defusion_history].size}" }
                { success: true, **state }
              end

              private

              def defusion_engine
                @defusion_engine ||= Legion::Extensions::Agentic::Affect::Defusion::Helpers::DefusionEngine.new
              end
            end
          end
        end
      end
    end
  end
end
