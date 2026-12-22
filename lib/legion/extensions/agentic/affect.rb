# frozen_string_literal: true

require 'legion/extensions/agentic/affect/version'
require 'legion/extensions/agentic/affect/settings'
require 'legion/extensions/agentic/affect/personality_state'
require 'legion/extensions/agentic/affect/reappraisal'
require 'legion/extensions/agentic/affect/emotion'
require 'legion/extensions/agentic/affect/motivation'
require 'legion/extensions/agentic/affect/reward'
require 'legion/extensions/agentic/affect/helpers/initiative_drive'
require 'legion/extensions/agentic/affect/resonance'

# Only the LegionIO host provides the clients' Lex mixin and actor classes.
if Legion::Extensions.const_defined?(:Helpers, false) && Legion::Extensions::Helpers.const_defined?(:Lex, false)
  require 'legion/extensions/agentic/affect/appraisal'
  require 'legion/extensions/agentic/affect/cognitive_empathy'
  require 'legion/extensions/agentic/affect/contagion'
  require 'legion/extensions/agentic/affect/defusion'
  require 'legion/extensions/agentic/affect/empathy'
  require 'legion/extensions/agentic/affect/fatigue'
  require 'legion/extensions/agentic/affect/flow'
  require 'legion/extensions/agentic/affect/interoception'
  require 'legion/extensions/agentic/affect/mood'
  require 'legion/extensions/agentic/affect/regulation'
  require 'legion/extensions/agentic/affect/resilience'
  require 'legion/extensions/agentic/affect/somatic_marker'
end

module Legion
  module Extensions
    module Agentic
      module Affect
        extend Legion::Extensions::Core if Legion::Extensions.const_defined? :Core, false

        def self.transport_required? = false
        def self.skills_required? = false
        def self.remote_invocable? = false
        def self.mcp_tools? = false
        def self.mcp_tools_deferred? = false
        def self.sticky_tools? = false
      end
    end
  end
end
