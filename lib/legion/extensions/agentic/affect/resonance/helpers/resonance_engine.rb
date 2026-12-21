# frozen_string_literal: true

require 'legion/logging'
require 'legion/extensions/agentic/affect/resonance/helpers/constants'
require 'legion/extensions/agentic/affect/resonance/helpers/category'

module Legion
  module Extensions
    module Agentic
      module Affect
        module Resonance
          module Helpers
            class ResonanceEngine
              include Legion::Logging::Helper

              attr_reader :vigilance

              def initialize(vigilance: Legion::Extensions::Agentic::Affect::Resonance::Helpers::Constants::DEFAULT_VIGILANCE, **)
                @vigilance  = vigilance.clamp(0.0, 1.0)
                @categories = {}
              end

              def present_input(input:, **)
                normalized = input.map { |v| v.to_f.clamp(0.0, 1.0) }
                match      = best_match(normalized)

                if match && match[:quality] >= @vigilance
                  resonate_with(match, normalized)
                else
                  create_category(normalized, prior_match: match)
                end
              end

              def best_match(input)
                return nil if @categories.empty?

                normalized = input.map { |v| v.to_f.clamp(0.0, 1.0) }
                best = nil

                @categories.each_value do |category|
                  quality = category.match_quality(input: normalized)
                  next unless best.nil? || quality > best[:quality]

                  best = { id: category.id, quality: quality }
                end

                best
              end

              def adjust_vigilance(amount:, **)
                @vigilance = (@vigilance + amount).clamp(0.0, 1.0)
                log.debug("[cognitive_resonance] vigilance adjusted to #{@vigilance.round(3)}")
                @vigilance
              end

              def category_count
                @categories.size
              end

              def resonance_report
                vigilance_lbl = Legion::Extensions::Agentic::Affect::Resonance::Helpers::Constants.vigilance_label(@vigilance)
                {
                  category_count:  @categories.size,
                  vigilance:       @vigilance,
                  vigilance_label: vigilance_lbl,
                  categories:      @categories.values.map(&:to_h)
                }
              end

              def to_h
                {
                  vigilance:      @vigilance,
                  category_count: @categories.size
                }
              end

              private

              def resonate_with(match, normalized)
                category = @categories[match[:id]]
                category.update_prototype!(input: normalized)
                log.debug("[cognitive_resonance] resonance with category #{match[:id][0..7]} " \
                          "quality=#{match[:quality].round(3)} vigilance=#{@vigilance.round(3)}")
                {
                  outcome:     :resonance,
                  category_id: match[:id],
                  quality:     match[:quality],
                  label:       Legion::Extensions::Agentic::Affect::Resonance::Helpers::Constants.match_label(match[:quality]),
                  created:     false
                }
              end

              def create_category(normalized, prior_match: nil)
                prune_if_full!
                category = Legion::Extensions::Agentic::Affect::Resonance::Helpers::Category.new(prototype: normalized)
                @categories[category.id] = category
                log.debug("[cognitive_resonance] new category #{category.id[0..7]} " \
                          "total=#{@categories.size} vigilance=#{@vigilance.round(3)}")
                {
                  outcome:     :new_category,
                  category_id: category.id,
                  quality:     prior_match ? prior_match[:quality] : 0.0,
                  label:       :new,
                  created:     true
                }
              end

              def prune_if_full!
                return unless @categories.size >= Legion::Extensions::Agentic::Affect::Resonance::Helpers::Constants::MAX_CATEGORIES

                oldest_id = @categories.min_by { |_, cat| cat.last_matched_at || Time.at(0) }.first
                @categories.delete(oldest_id)
                log.debug("[cognitive_resonance] pruned oldest category #{oldest_id[0..7]}")
              end
            end
          end
        end
      end
    end
  end
end
