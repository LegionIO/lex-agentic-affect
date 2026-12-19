# frozen_string_literal: true

require 'legion/settings'
require 'legion/settings/helper'
require 'legion/settings/deep_merge'
require 'legion/extensions/agentic/affect/reward/helpers/constants'

module Legion
  module Extensions
    module Agentic
      module Affect
        # Helpers also run before host discovery registers the extension.
        extend Legion::Settings::Helper

        def self.default_settings(**)
          {
            initiative_drive: { report_limit: Legion::Extensions::Agentic::Affect::Reward::Helpers::Constants::MAX_REWARD_HISTORY },
            reappraisal:      { llm_enabled: true, max_tokens: 256 }
          }
        end
      end
    end
  end
end
