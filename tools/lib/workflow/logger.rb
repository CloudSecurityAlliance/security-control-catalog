module Workflow
  class Logger
    def debug(message)
      puts "::debug::#{message}"
    end

    def notice(message, title: nil, file: nil, line: nil, col: nil)
      log(:info, message, title: title, file: file, line: line, col: col)
    end

    def warning(message, title: nil, file: nil, line: nil, col: nil)
      log(:warning, message, title: title, file: file, line: line, col: col)
    end

    def error(message, title: nil, file: nil, line: nil, col: nil)
      log(:error, message, title: title, file: file, line: line, col: col)
    end

    def fatal(message, title: nil, file: nil, line: nil, col: nil)
      log(:error, message, title: title, file: file, line: line, col: col)
      exit(false)
    end

    private

    def log(level, message, **params)
      extras = params.compact.map { |key, value| "#{key}=#{value}" }
      if extras.any?
        puts "::#{level.to_s} #{extras.join(',')}::#{message}"
      else
        puts "::#{level.to_s}::#{message}"
      end
    end
  end
end
