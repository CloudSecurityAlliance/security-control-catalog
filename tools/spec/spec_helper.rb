require 'fileutils'
require 'tmpdir'
require 'tempfile'
require 'yaml'

$LOAD_PATH.unshift File.expand_path('../lib', __dir__)

require 'workflow'
require 'yaml_include'
require 'catalog'
require 'catalog_list'
require 'reference_validator'
require 'allowed_values_validator'

include Workflow

RSpec.configure do |config|
  config.before(:each) do
    allow(Log).to receive(:debug)
    allow(Log).to receive(:notice)
    allow(Log).to receive(:warning)
    allow(Log).to receive(:error)
    allow(Log).to receive(:log_with_chain)
    allow(Log).to receive(:fatal) { |msg| raise msg }
    allow(Log).to receive(:group).and_yield
  end
end
