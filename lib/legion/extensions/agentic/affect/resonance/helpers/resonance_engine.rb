# frozen_string_literal: true

require 'legion/logging'
require 'legion/extensions/agentic/affect/settings'
require 'legion/extensions/agentic/affect/helpers/validation'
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

              def initialize(vigilance: nil, **)
                @vigilance = vigilance&.clamp(0.0, 1.0)
                @categories = {}
              end

              # The constructor and adjust_vigilance set an explicit engine state.
              # An unadjusted engine continues to follow the active profile.
              def vigilance(default: Legion::Extensions::Agentic::Affect.settings[:resonance][:vigilance], **)
                return @vigilance unless @vigilance.nil?

                Legion::Extensions::Agentic::Affect::Helpers::Validation.fraction!(value: default, path: 'resonance.vigilance')
                default
              end

              def present_input(input:, **)
                resonance = Legion::Extensions::Agentic::Affect.settings[:resonance]
                raise ArgumentError, 'resonance must be a hash' unless resonance.is_a?(Hash)

                threshold = vigilance(default: resonance[:vigilance])
                limit = resonance[:max_categories]
                rate = resonance[:learning_rate]
                Legion::Extensions::Agentic::Affect::Helpers::Validation.nonnegative_integer!(value: limit, path: 'resonance.max_categories')
                Legion::Extensions::Agentic::Affect::Helpers::Validation.fraction!(value: rate, path: 'resonance.learning_rate')
                prune!(limit: limit)
                normalized = input.map { |v| v.to_f.clamp(0.0, 1.0) }
                match      = best_match(normalized)

                if match && match[:quality] >= threshold
                  resonate_with(match: match, normalized: normalized, threshold: threshold, rate: rate)
                else
                  create_category(normalized: normalized, prior_match: match, threshold: threshold, limit: limit)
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
                @vigilance = (vigilance + amount).clamp(0.0, 1.0)
                log.debug("[cognitive_resonance] vigilance adjusted to #{@vigilance.round(3)}")
                @vigilance
              end

              def category_count
                @categories.size
              end

              def resonance_report
                threshold = vigilance
                vigilance_lbl = Legion::Extensions::Agentic::Affect::Resonance::Helpers::Constants.vigilance_label(threshold)
                {
                  category_count:  @categories.size,
                  vigilance:       threshold,
                  vigilance_label: vigilance_lbl,
                  categories:      @categories.values.map(&:to_h)
                }
              end

              def to_h
                {
                  vigilance:      vigilance,
                  category_count: @categories.size
                }
              end

              private

              def resonate_with(match:, normalized:, threshold:, rate:, **)
                category = @categories[match[:id]]
                category.update_prototype!(input: normalized, learning_rate: rate)
                log.debug("[cognitive_resonance] resonance with category #{match[:id][0..7]} " \
                          "quality=#{match[:quality].round(3)} vigilance=#{threshold.round(3)}")
                {
                  outcome:     :resonance,
                  category_id: match[:id],
                  quality:     match[:quality],
                  label:       Legion::Extensions::Agentic::Affect::Resonance::Helpers::Constants.match_label(match[:quality]),
                  created:     false
                }
              end

              def create_category(normalized:, prior_match:, threshold:, limit:, **)
                prune!(limit: limit - 1) if limit.positive?
                category = Legion::Extensions::Agentic::Affect::Resonance::Helpers::Category.new(prototype: normalized)
                @categories[category.id] = category if limit.positive?
                log.debug("[cognitive_resonance] new category #{category.id[0..7]} " \
                          "total=#{@categories.size} vigilance=#{threshold.round(3)}")
                {
                  outcome:     :new_category,
                  category_id: category.id,
                  quality:     prior_match ? prior_match[:quality] : 0.0,
                  label:       :new,
                  created:     true
                }
              end

              def prune!(limit:, **)
                excess = @categories.size - limit
                return unless excess.positive?

                oldest = @categories.values.min_by(excess) { |category| category.last_matched_at || Time.at(0) }
                oldest.each { |category| @categories.delete(category.id) }
                log.debug("[cognitive_resonance] pruned #{excess} oldest categories")
              end
            end
          end
        end
      end
    end
  end
end
