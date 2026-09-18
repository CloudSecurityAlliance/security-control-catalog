require 'spec_helper'
require 'stringio'

RSpec.describe Workflow::TerminalLogger do
  subject(:logger) { Workflow::TerminalLogger.new }

  def capture
    old = $stdout
    $stdout = StringIO.new
    yield
    $stdout.string
  ensure
    $stdout = old
  end

  # Strip ANSI escape sequences so content assertions don't depend on color codes.
  def strip_ansi(str)
    str.gsub(/\e\[[0-9;]*m/, '')
  end

  # ── log ──────────────────────────────────────────────────────────────────────

  describe '#log' do
    it 'includes the upcased level name' do
      out = strip_ansi(capture { logger.log(:error, 'bad') })
      expect(out).to include('[ERROR]')
    end

    it 'includes the message' do
      out = strip_ansi(capture { logger.log(:notice, 'all good') })
      expect(out).to include('all good')
    end

    it 'includes file and line when provided' do
      out = strip_ansi(capture { logger.log(:error, 'oops', file: 'foo.yaml', line: 5) })
      expect(out).to include('foo.yaml:5:')
    end

    it 'omits the location prefix when no file or line is given' do
      out = strip_ansi(capture { logger.log(:error, 'oops') })
      expect(out).not_to match(/:\d+:/)
    end

    it 'applies a color escape sequence for error' do
      out = capture { logger.log(:error, 'bad') }
      expect(out).to include("\e[31m")
    end

    it 'applies a color escape sequence for warning' do
      out = capture { logger.log(:warning, 'watch out') }
      expect(out).to include("\e[33m")
    end

    it 'applies a color escape sequence for notice' do
      out = capture { logger.log(:notice, 'ok') }
      expect(out).to include("\e[32m")
    end

    it 'applies a dim escape sequence for debug' do
      out = capture { logger.log(:debug, 'verbose') }
      expect(out).to include("\e[2m")
    end

    it 'resets color after the level tag' do
      out = capture { logger.log(:error, 'bad') }
      expect(out).to include("\e[0m")
    end
  end

  # ── group ─────────────────────────────────────────────────────────────────────

  describe '#group' do
    it 'prints the group title' do
      out = strip_ansi(capture { logger.group('My Section') { } })
      expect(out).to include('My Section')
    end

    it 'prints the title in bold' do
      out = capture { logger.group('My Section') { } }
      expect(out).to include("\e[1m")
    end

    it 'indents log output inside the group by 2 spaces' do
      out = strip_ansi(capture { logger.group('G') { logger.log(:error, 'msg') } })
      lines = out.lines
      expect(lines[1]).to start_with('  ')
    end

    it 'restores indentation after the group ends' do
      capture { logger.group('G') { } }
      out = strip_ansi(capture { logger.log(:error, 'after') })
      expect(out).to start_with('[ERROR]')
    end

    it 'indents nested groups by an additional 2 spaces' do
      out = strip_ansi(capture do
        logger.group('Outer') do
          logger.group('Inner') do
            logger.log(:notice, 'deep')
          end
        end
      end)
      lines = out.lines
      title_line  = lines.find { |l| l.include?('Inner') }
      content_line = lines.find { |l| l.include?('deep') }
      expect(title_line).to  start_with('  ')
      expect(content_line).to start_with('    ')
    end

    it 'restores indentation even when the block raises' do
      capture { logger.group('G') { raise 'boom' } rescue nil }
      out = strip_ansi(capture { logger.log(:error, 'after') })
      expect(out).to start_with('[ERROR]')
    end
  end

  # ── integration with LoggerMethods ───────────────────────────────────────────

  describe 'inherited convenience methods' do
    it 'error calls log with level :error' do
      out = strip_ansi(capture { logger.error('broke') })
      expect(out).to include('[ERROR]')
      expect(out).to include('broke')
    end

    it 'notice calls log with level :notice' do
      out = strip_ansi(capture { logger.notice('ok') })
      expect(out).to include('[NOTICE]')
    end

    it 'warning calls log with level :warning' do
      out = strip_ansi(capture { logger.warning('careful') })
      expect(out).to include('[WARNING]')
    end

    it 'fatal calls log then exits' do
      expect { capture { logger.fatal('die') } }.to raise_error(SystemExit)
    end
  end
end
