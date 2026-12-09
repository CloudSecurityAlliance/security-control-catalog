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
require 'csa/structure_validator'

RSpec.configure do |config|
  config.before(:each) do
    allow(Workflow.logger).to receive(:debug)
    allow(Workflow.logger).to receive(:notice)
    allow(Workflow.logger).to receive(:warning)
    allow(Workflow.logger).to receive(:error)
    allow(Workflow.logger).to receive(:log_with_chain)
    allow(Workflow.logger).to receive(:fatal) { |msg| raise msg }
    allow(Workflow.logger).to receive(:group).and_yield
  end
end
