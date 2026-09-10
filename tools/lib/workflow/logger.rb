module Workflow
  class Logger
    def debug(message)
      puts "::debug::#{message}"
    end

    def group(title)
      puts "::group::#{title}"
      yield
    ensure
      puts "::endgroup::"
    end

    def notice(message, title: nil, file: nil, line: nil, col: nil)
      log(:notice, message, title: title, file: file, line: line, col: col)
    end

    def warning(message, title: nil, file: nil, line: nil, col: nil)
      log(:warning, message, title: title, file: file, line: line, col: col)
    end

    def error(message, title: nil, file: nil, line: nil, col: nil)
      log(:error, message, title: title, file: file, line: line, col: col)
    end

    def log_with_chain(message, loc)
      return error(message) unless loc
      error(message, file: loc[:file], line: loc[:line], col: loc[:column])
      (loc[:chain] || []).each do |frame|
        error("  included from", file: frame[:file], line: frame[:line], col: frame[:column])
      end
    end

    def fatal(message, title: nil, file: nil, line: nil, col: nil)
      log(:error, message, title: title, file: file, line: line, col: col)
      exit(false)
    end

    private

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
