require 'spec_helper'

RSpec.describe Workflow::Logger do
  subject(:logger) { Workflow::Logger.new }

  def capture
    old = $stdout
    $stdout = StringIO.new
    yield
    $stdout.string
  ensure
    $stdout = old
  end

  # ── individual levels ────────────────────────────────────────────────────────

  describe '#debug' do
    it 'emits ::debug:: format' do
      expect(capture { logger.debug('hello') }.strip).to eq('::debug::hello')
    end
  end

  describe '#notice' do
    it 'emits ::notice:: without params' do
      expect(capture { logger.notice('fyi') }.strip).to eq('::notice::fyi')
    end

    it 'emits ::notice with file and line when provided' do
      out = capture { logger.notice('fyi', file: 'foo.yaml', line: 3) }.strip
      expect(out).to eq('::notice file=foo.yaml,line=3::foo.yaml:3: fyi')
    end
  end

  describe '#warning' do
    it 'emits ::warning:: format' do
      expect(capture { logger.warning('watch out') }.strip).to eq('::warning::watch out')
    end
  end

  describe '#error' do
    it 'emits ::error:: without params' do
      expect(capture { logger.error('broke') }.strip).to eq('::error::broke')
    end

    it 'emits ::error with file and line' do
      out = capture { logger.error('broke', file: 'foo.yaml', line: 5) }.strip
      expect(out).to eq('::error file=foo.yaml,line=5::foo.yaml:5: broke')
    end

    it 'emits ::error with file, line, and col' do
      out = capture { logger.error('broke', file: 'foo.yaml', line: 5, col: 3) }.strip
      expect(out).to eq('::error file=foo.yaml,line=5,col=3::foo.yaml:5: broke')
    end

    it 'omits nil params from the annotation' do
      out = capture { logger.error('broke', file: 'foo.yaml', line: nil) }.strip
      expect(out).to eq('::error file=foo.yaml::foo.yaml: broke')
    end
  end

  describe '#group' do
    it 'emits ::group:: with the title then ::endgroup:: after the block' do
      out = capture { logger.group('My Section') { } }
      expect(out).to eq("::group::My Section\n::endgroup::\n")
    end

    it 'yields to the block so inner output appears between the markers' do
      out = capture { logger.group('G') { logger.error('inside') } }
      expect(out.lines.map(&:strip)).to eq([
        '::group::G',
        '::error::inside',
        '::endgroup::'
      ])
    end

    it 'emits ::endgroup:: even when the block raises' do
      io = StringIO.new
      old_stdout = $stdout
      $stdout = io
      begin
        logger.group('G') { raise 'boom' }
      rescue RuntimeError
        # expected
      ensure
        $stdout = old_stdout
      end
      expect(io.string).to include("::endgroup::")
    end
  end

  describe '#fatal' do
    it 'calls exit' do
      expect { capture { logger.fatal('die') } }.to raise_error(SystemExit)
    end
  end

  # ── log_with_chain ───────────────────────────────────────────────────────────

  describe '#log_with_chain' do
    it 'emits a plain error when loc is nil' do
      out = capture { logger.log_with_chain('msg', nil) }.strip
      expect(out).to eq('::error::msg')
    end

    it 'emits an error with file and line from the location node' do
      loc = { file: 'foo.yaml', line: 7, column: 3, chain: [] }
      out = capture { logger.log_with_chain('msg', loc) }.strip
      expect(out).to include('file=foo.yaml')
      expect(out).to include('line=7')
      expect(out).to include('foo.yaml:7: msg')
    end

    it 'emits one additional error line per chain frame' do
      loc = {
        file: 'child.yaml', line: 2, column: 1,
        chain: [
          { file: 'mid.yaml',  line: 8, column: 1 },
          { file: 'root.yaml', line: 4, column: 1 }
        ]
      }
      lines = capture { logger.log_with_chain('msg', loc) }.strip.split("\n")
      expect(lines.size).to eq(3)
      expect(lines[1]).to include('mid.yaml')
      expect(lines[2]).to include('root.yaml')
    end
  end
end
