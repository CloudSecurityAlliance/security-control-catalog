require_relative "logger_methods"

module Workflow
  class Logger
    include LoggerMethods

    def group(title)
      puts "::group::#{title}"
      yield
    ensure
      puts "::endgroup::"
    end

    def log(level, message, **params)
      location_parts = [params[:file], params[:line]].compact
      location_prefix = location_parts.empty? ? '' : "#{location_parts.join(':')}: "

      extras = params.compact.map { |key, value| "#{key}=#{value}" }
      if extras.any?
        puts "::#{level} #{extras.join(',')}::#{location_prefix}#{message}"
      else
        puts "::#{level}::#{message}"
      end
    end
  end
end
