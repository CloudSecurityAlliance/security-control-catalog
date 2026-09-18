require_relative "./catalog"

class CatalogList
  attr_reader :catalogs, :catalog_validations

  def initialize
    @catalogs = []
    @catalog_validations = {}
    @mappings_validated = false
    @origins_validated = false
  end

  def load_from(*sources)
    sources.each do |source|
      Dir.glob("#{source}/*/*/*/catalog.*").sort.each do |yaml_catalog|
        catalog = Catalog.from_path(yaml_catalog)
        if catalog.load
          add(catalog)
          @catalog_validations[yaml_catalog] = true
        else
          Workflow.logger.error "Failed to load #{yaml_catalog}"
          @catalog_validations[yaml_catalog] = false
        end
      end
    end
    catalogs_validated?
  end

  def validate
    validate_catalogs && validate_mappings && validate_origins
  end

  def validate_catalogs
    validated = true
    catalogs.each do |catalog|
      Workflow.logger.group(catalog.filename) do
        if catalog.validate
          Workflow.logger.notice "Catalog #{catalog.filename} is valid"
        else
          Workflow.logger.error "Catalog #{catalog.filename} failed validation"
          @catalog_validations[catalog.filename] = false
          validated = false
        end
      end
    end
    validated
  end

  def add(catalog)
    @catalogs << catalog
  end

  def size
    @catalogs.size
  end

  def mappings_validated?
    @mappings_validated
  end

  def origins_validated?
    @origins_validated
  end

  def catalogs_validated?
    catalog_validations.values.none? { |value| value==false }
  end

  def validated?
    catalogs_validated? && mappings_validated? && origins_validated?
  end

  def validate_mappings
    @mappings_validated = true
    @catalogs.each do |catalog|
      next unless catalog.content['mappings']

      Workflow.logger.group "Checking mappings in #{catalog.filename}" do
        catalog.content['mappings'].each_with_index do |mapping_set, mapping_set_index|
          if mapping_set['target_resources']
            @mappings_validated = false unless validate_multi_mapping(mapping_set, catalog, mapping_set_index)
          elsif mapping_set['target_resource']
            @mappings_validated = false unless validate_single_mapping(mapping_set, catalog, mapping_set_index)
          end
        end
      end
    end
    @mappings_validated
  end

  def validate_origins
    @origins_validated = true
    @catalogs.each do |catalog|
      collect_origin_refs(catalog).each do |component_id, origin_ref|
        @origins_validated = false unless validate_origin_ref(origin_ref, component_id, catalog)
      end
    end
    @origins_validated
  end

  private

  def collect_origin_refs(catalog)
    refs = []
    walk_components(catalog.content['components'] || []) do |component|
      (component['origin'] || []).each { |ref| refs << [component['id'], ref] }
    end
    refs
  end

  def walk_components(components, &block)
    components.each do |component|
      block.call(component)
      walk_components(component['components'] || [], &block)
    end
  end

  def validate_origin_ref(origin_ref, component_id, source_catalog)
    hash_pos = origin_ref.index('#')
    catalog_path   = origin_ref[0, hash_pos]
    ref_control_id = origin_ref[(hash_pos + 1)..]
    segments       = catalog_path.delete_prefix('/catalogs/').split('/')
    target_catalog = catalog_index[[segments[0], segments[1], segments[2]]]

    unless target_catalog
      Workflow.logger.error "Origin catalog not found: #{catalog_path} (referenced from '#{component_id}')",
        file: source_catalog.filename
      return false
    end

    unless target_catalog.includes_component_id?(ref_control_id)
      Workflow.logger.error "Unknown origin control '#{ref_control_id}' in #{catalog_path} (referenced from '#{component_id}')",
        file: source_catalog.filename
      return false
    end

    true
  end

  def validate_gap_consistency(gap_level, targets, entry_loc)
    return true unless gap_level

    if gap_level == 'Full Gap' && targets.any?
      loc = entry_loc&.dig(:children, 'targets')
      Workflow.logger.log_with_chain "'Full Gap' entry must have empty targets (#{targets.size} found)", loc || entry_loc
      return false
    end

    if gap_level != 'Full Gap' && targets.empty?
      loc = entry_loc&.dig(:children, 'gap_level')
      Workflow.logger.log_with_chain "'#{gap_level}' entry must have at least one target", loc || entry_loc
      return false
    end

    true
  end

  def catalog_index
    @catalog_index ||= @catalogs.each_with_object({}) do |catalog, index|
      index[[catalog.organization, catalog.name, catalog.version]] = catalog
    end
  end

  def find_catalog(resource_path)
    return nil unless resource_path&.start_with?('/catalogs/')
    segments = resource_path.delete_prefix('/catalogs/').split('/')
    return nil unless segments.size >= 3
    catalog_index[[segments[0], segments[1], segments[2]]]
  end

  def validate_single_mapping(mapping_set, source_catalog, mapping_set_index)
    target_path = mapping_set['target_resource']
    target_catalog = find_catalog(target_path)
    unless target_catalog
      Workflow.logger.error "Mapping target catalog not found: #{target_path}", file: source_catalog.filename
      return false
    end

    valid = true
    (mapping_set['entries'] || []).each_with_index do |entry, entry_index|
      entry_loc = YamlInclude.locate(source_catalog.locations,
        ['mappings', mapping_set_index, 'entries', entry_index])
      targets = entry['targets'] || []
      valid = false unless validate_gap_consistency(entry['gap_level'], targets, entry_loc)
      targets.each_with_index do |target_ref, target_index|
        unless target_catalog.includes_component_id?(target_ref)
          loc = YamlInclude.locate(source_catalog.locations,
            ['mappings', mapping_set_index, 'entries', entry_index, 'targets', target_index])
          Workflow.logger.log_with_chain "Unknown target reference '#{target_ref}' in #{target_catalog.filename}", loc
          valid = false
        end
      end
    end
    valid
  end

  def validate_multi_mapping(mapping_set, source_catalog, mapping_set_index)
    alias_to_path = mapping_set['target_resources']
    catalog_for_alias = alias_to_path.each_with_object({}) do |(alias_name, resource_path), result|
      catalog = find_catalog(resource_path)
      unless catalog
        Workflow.logger.error "Mapping target catalog not found for alias '#{alias_name}': #{resource_path}",
          file: source_catalog.filename
      end
      result[alias_name] = catalog
    end

    valid = catalog_for_alias.values.none?(&:nil?)
    (mapping_set['entries'] || []).each_with_index do |entry, entry_index|
      entry_loc = YamlInclude.locate(source_catalog.locations,
        ['mappings', mapping_set_index, 'entries', entry_index])
      targets = entry['targets'] || []
      valid = false unless validate_gap_consistency(entry['gap_level'], targets, entry_loc)
      targets.each_with_index do |target_ref, target_index|
        alias_separator = target_ref.index(':')
        unless alias_separator
          loc = YamlInclude.locate(source_catalog.locations,
            ['mappings', mapping_set_index, 'entries', entry_index, 'targets', target_index])
          Workflow.logger.log_with_chain "Target '#{target_ref}' missing alias prefix (expected 'alias:id')", loc
          valid = false
          next
        end

        alias_name   = target_ref[0, alias_separator]
        component_id = target_ref[(alias_separator + 1)..]
        target_catalog = catalog_for_alias[alias_name]

        unless target_catalog
          loc = YamlInclude.locate(source_catalog.locations,
            ['mappings', mapping_set_index, 'entries', entry_index, 'targets', target_index])
          Workflow.logger.log_with_chain "Unknown alias '#{alias_name}' in target '#{target_ref}'", loc
          valid = false
          next
        end

        unless target_catalog.includes_component_id?(component_id)
          loc = YamlInclude.locate(source_catalog.locations,
            ['mappings', mapping_set_index, 'entries', entry_index, 'targets', target_index])
          Workflow.logger.log_with_chain "Unknown component '#{component_id}' in #{target_catalog.filename} (alias '#{alias_name}')", loc
          valid = false
        end
      end
    end
    valid
  end

end
