require_relative "logger_methods"

module Workflow
  class TerminalLogger
    include LoggerMethods

    LEVEL_COLOR = {
      debug:   "\e[2m",    # dim
      notice:  "\e[32m",   # green
      warning: "\e[33m",   # yellow
      error:   "\e[31m",   # red
    }.freeze

    RESET = "\e[0m"
    BOLD  = "\e[1m"
    DIM   = "\e[2m"

    def initialize
      @indent = 0
    end

    def group(title)
      $stdout.puts "#{indent}#{BOLD}#{title}#{RESET}"
      @indent += 1
      yield
    ensure
      @indent -= 1
    end

    def log(level, message, **params)
      color    = LEVEL_COLOR[level] || RESET
      location = location_prefix(params)
      $stdout.puts "#{indent}#{color}[#{level.upcase}]#{RESET} #{location}#{message}"
    end

    private

    def indent
      "  " * @indent
    end

    def location_prefix(params)
      parts = [params[:file], params[:line]].compact
      return "" if parts.empty?
      "#{DIM}#{parts.join(':')}:#{RESET} "
    end
  end
end
