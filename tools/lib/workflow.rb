require_relative "./workflow/logger_methods.rb"
require_relative "./workflow/logger.rb"
require_relative "./workflow/terminal_logger.rb"
require_relative "./workflow/summary.rb"

module Workflow
  @logger = Logger.new

  class << self
    attr_accessor :logger
  end
end
