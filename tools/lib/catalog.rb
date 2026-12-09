require 'json'
require 'set'
require_relative './yaml_include'
require_relative './workflow'
require_relative './allowed_values_validator'
require_relative './reference_validator'
require_relative './csa/structure_validator'
require 'json_schemer'

class Catalog
  attr_reader :filename,
    :namespace,
    :organization,
    :version,
    :name,
    :content,
    :locations,
    :errors

  def self.from_path(filename)
    namespace, organization, name, version, _ = filename.split('/')
    unless organization && name && version
      raise ArgumentError.new("Bad catalog filename: #{filename}")
    end
    new(filename, namespace: namespace, organization: organization, name: name, version: version, built_from_path: true)
  end

  def initialize(filename, organization:, name:, version:, namespace: nil, built_from_path: false)
    @filename = filename
    @namespace = namespace
    @organization = organization
    @name = name
    @version = version
    @built_from_path = built_from_path
  end

  def load
    @content, @locations = YamlInclude.load_file_with_locations(filename)
    true
  rescue YamlInclude::SyntaxErrorWrapper => error
    Workflow.logger.error(error.problem, file: error.file, line: error.line, col: error.column)
    nil
  rescue YamlInclude::IncludeError => error
    error.chain.each_with_index do |source, i|
      if i == 0
        Workflow.logger.error(error.problem, file: source[:file], line: source[:line], col: source[:column])
      else
        Workflow.logger.error("  included from", file: source[:file], line: source[:line], col: source[:column])
      end
    end
    nil
  end

  def validate
    validate_schema &&
      validate_version &&
      validate_unique_ids &&
      validate_references &&
      validate_allowed_values &&
      validate_csa_structure
  end

  SCHEMA_PATH = File.expand_path('../../schema/catalog.schema.json', __dir__)

  def validate_schema
    schema = JSON.parse(File.read(SCHEMA_PATH))
    errors = JSONSchemer.schema(schema).validate(self.content)
    errors.each do |error|
      path = YamlInclude.path_from_json_pointer(error['data_pointer'])
      loc  = YamlInclude.locate(locations, path)

      Workflow.logger.error error['error'], file: loc[:file], line: loc[:line], col: loc[:column]
    end
    errors.none?
  rescue Errno::ENOENT => error
    Workflow.logger.error error.message
  end

  def validate_version
    return true if content['version'] == version
    return true if content['version'].start_with?("#{version}.")
    loc = YamlInclude.locate(locations, ["version"])
    if @built_from_path
      Workflow.logger.error "version in file path (#{version}) does not match version in catalog (#{content['version']})",
        file: loc[:file], line: loc[:line], col: loc[:column]
    else
      Workflow.logger.error "version in catalog (#{content['version']}) does not match expected version (#{version})",
        file: loc[:file], line: loc[:line], col: loc[:column]
    end
    false
  end

  def validate_unique_ids
    seen = {}
    valid = true
    each_component_id(content['components'] || [], locations&.dig(:children, 'components')) do |id, loc|
      if seen[id]
        Workflow.logger.log_with_chain "Duplicate component id '#{id}'", loc
        first_loc = seen[id]
        Workflow.logger.error "  first seen here", file: first_loc[:file], line: first_loc[:line], col: first_loc[:column]
        valid = false
      else
        seen[id] = loc
      end
    end
    valid
  end

  def validate_references
    ReferenceValidator.new(self).validate
  end

  def validate_allowed_values
    AllowedValuesValidator.new(content, locations, component_ids: component_ids).validate
  end

  def validate_csa_structure
    return true unless organization == 'cloudsecurityalliance.org'
    CSA::StructureValidator.new(self).validate
  end

  def component_ids
    @component_ids ||= collect_ids(content['components'] || [])
  end

  def includes_component_id?(ref)
    component_ids.include? ref
  end

  private

  def collect_ids(components)
    components.each_with_object(Set.new) do |c, ids|
      ids << c['id'] if c['id']
      ids.merge(collect_ids(c['components'] || []))
    end
  end

  def each_component_id(components, components_loc, &block)
    components.each_with_index do |component, index|
      component_loc = components_loc&.dig(:children, index)
      yield component['id'], component_loc&.dig(:children, 'id') if component['id']
      each_component_id(component['components'] || [], component_loc&.dig(:children, 'components'), &block)
    end
  end
end
