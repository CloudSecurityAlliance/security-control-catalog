module Workflow
  module LoggerMethods
    def debug(message)
      log(:debug, message)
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
  end
end
