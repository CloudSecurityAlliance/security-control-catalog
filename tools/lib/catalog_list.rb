class CatalogList
  def initialize
    @catalogs = []
  end

  def add(catalog)
    @catalogs << catalog
  end

  def validate_mappings
    valid = true
    @catalogs.each do |catalog|
      (catalog.content['mappings'] || []).each_with_index do |mapping_set, mapping_set_index|
        if mapping_set['target_resources']
          valid = false unless validate_multi_mapping(mapping_set, catalog, mapping_set_index)
        elsif mapping_set['target_resource']
          valid = false unless validate_single_mapping(mapping_set, catalog, mapping_set_index)
        end
      end
    end
    valid
  end

  private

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
      Log.error "Mapping target catalog not found: #{target_path}", file: source_catalog.filename
      return false
    end

    valid = true
    (mapping_set['entries'] || []).each_with_index do |entry, entry_index|
      (entry['targets'] || []).each_with_index do |target_ref, target_index|
        unless target_catalog.includes_component_id?(target_ref)
          loc = YamlInclude.locate(source_catalog.locations,
            ['mappings', mapping_set_index, 'entries', entry_index, 'targets', target_index])
          log_with_chain "Unknown target reference '#{target_ref}' in #{target_catalog.filename}", loc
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
        Log.error "Mapping target catalog not found for alias '#{alias_name}': #{resource_path}",
          file: source_catalog.filename
      end
      result[alias_name] = catalog
    end

    valid = catalog_for_alias.values.none?(&:nil?)
    (mapping_set['entries'] || []).each_with_index do |entry, entry_index|
      (entry['targets'] || []).each_with_index do |target_ref, target_index|
        alias_separator = target_ref.index(':')
        unless alias_separator
          loc = YamlInclude.locate(source_catalog.locations,
            ['mappings', mapping_set_index, 'entries', entry_index, 'targets', target_index])
          log_with_chain "Target '#{target_ref}' missing alias prefix (expected 'alias:id')", loc
          valid = false
          next
        end

        alias_name   = target_ref[0, alias_separator]
        component_id = target_ref[(alias_separator + 1)..]
        target_catalog = catalog_for_alias[alias_name]

        unless target_catalog
          loc = YamlInclude.locate(source_catalog.locations,
            ['mappings', mapping_set_index, 'entries', entry_index, 'targets', target_index])
          log_with_chain "Unknown alias '#{alias_name}' in target '#{target_ref}'", loc
          valid = false
          next
        end

        unless target_catalog.includes_component_id?(component_id)
          loc = YamlInclude.locate(source_catalog.locations,
            ['mappings', mapping_set_index, 'entries', entry_index, 'targets', target_index])
          log_with_chain "Unknown component '#{component_id}' in #{target_catalog.filename} (alias '#{alias_name}')", loc
          valid = false
        end
      end
    end
    valid
  end

  def log_with_chain(message, loc)
    return Log.error(message) unless loc
    Log.error(message, file: loc[:file], line: loc[:line], col: loc[:column])
    (loc[:chain] || []).each do |frame|
      Log.error("  included from", file: frame[:file], line: frame[:line], col: frame[:column])
    end
  end
end
