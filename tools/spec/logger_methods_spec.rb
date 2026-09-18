require 'spec_helper'
require 'stringio'

RSpec.describe Workflow::LoggerMethods do
  # Minimal logger: records every log call as [level, message, params].
  let(:logger) do
    Class.new do
      include Workflow::LoggerMethods

      attr_reader :calls

      def initialize
        @calls = []
      end

      def group(title)
        yield
      end

      def log(level, message, **params)
        @calls << { level: level, message: message, **params }
      end
    end.new
  end

  it 'debug delegates to log with level :debug' do
    logger.debug('msg')
    expect(logger.calls).to include(hash_including(level: :debug, message: 'msg'))
  end

  it 'notice delegates to log with level :notice' do
    logger.notice('msg')
    expect(logger.calls).to include(hash_including(level: :notice, message: 'msg'))
  end

  it 'warning delegates to log with level :warning' do
    logger.warning('msg')
    expect(logger.calls).to include(hash_including(level: :warning, message: 'msg'))
  end

  it 'error delegates to log with level :error' do
    logger.error('msg')
    expect(logger.calls).to include(hash_including(level: :error, message: 'msg'))
  end

  it 'error forwards file and line to log' do
    logger.error('msg', file: 'foo.yaml', line: 3)
    expect(logger.calls).to include(hash_including(level: :error, file: 'foo.yaml', line: 3))
  end

  it 'fatal delegates to log with level :error then exits' do
    expect { logger.fatal('die') }.to raise_error(SystemExit)
    expect(logger.calls).to include(hash_including(level: :error, message: 'die'))
  end

  describe '#log_with_chain' do
    it 'calls error with the message when loc is nil' do
      logger.log_with_chain('msg', nil)
      expect(logger.calls).to include(hash_including(level: :error, message: 'msg'))
    end

    it 'calls error with file and line from the location node' do
      loc = { file: 'foo.yaml', line: 7, column: 3, chain: [] }
      logger.log_with_chain('msg', loc)
      expect(logger.calls).to include(hash_including(level: :error, message: 'msg', file: 'foo.yaml', line: 7))
    end

    it 'emits one additional error call per chain frame' do
      loc = {
        file: 'child.yaml', line: 2, column: 1,
        chain: [
          { file: 'mid.yaml',  line: 8, column: 1 },
          { file: 'root.yaml', line: 4, column: 1 }
        ]
      }
      logger.log_with_chain('msg', loc)
      expect(logger.calls.size).to eq(3)
      expect(logger.calls[1][:file]).to eq('mid.yaml')
      expect(logger.calls[2][:file]).to eq('root.yaml')
    end
  end
end
