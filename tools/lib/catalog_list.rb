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
      (catalog.content['mappings'] || []).each do |mapping_set|
        if mapping_set['target_resources']
          valid = false unless validate_multi_mapping(mapping_set, catalog)
        elsif mapping_set['target_resource']
          valid = false unless validate_single_mapping(mapping_set, catalog)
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
    parts = resource_path.delete_prefix('/catalogs/').split('/')
    return nil unless parts.size >= 3
    catalog_index[[parts[0], parts[1], parts[2]]]
  end

  def validate_single_mapping(mapping_set, source_catalog)
    target_path = mapping_set['target_resource']
    target_catalog = find_catalog(target_path)
    unless target_catalog
      Log.error "Mapping target catalog not found: #{target_path}", file: source_catalog.filename
      return false
    end

    valid = true
    (mapping_set['entries'] || []).each do |entry|
      (entry['targets'] || []).each do |ref_str|
        unless target_catalog.includes_component_id?(ref_str)
          Log.error "Unknown target reference '#{ref_str}' in #{target_catalog.filename}",
            file: source_catalog.filename
          valid = false
        end
      end
    end
    valid
  end

  def validate_multi_mapping(mapping_set, source_catalog)
    alias_map = mapping_set['target_resources']
    catalog_for_alias = alias_map.each_with_object({}) do |(alias_name, resource_path), map|
      catalog = find_catalog(resource_path)
      unless catalog
        Log.error "Mapping target catalog not found for alias '#{alias_name}': #{resource_path}",
          file: source_catalog.filename
      end
      map[alias_name] = catalog
    end

    valid = catalog_for_alias.values.none?(&:nil?)
    (mapping_set['entries'] || []).each do |entry|
      (entry['targets'] || []).each do |ref_str|
        colon_idx = ref_str.index(':')
        unless colon_idx
          Log.error "Target '#{ref_str}' missing alias prefix (expected 'alias:id')",
            file: source_catalog.filename
          valid = false
          next
        end

        alias_name  = ref_str[0, colon_idx]
        component_id = ref_str[(colon_idx + 1)..]
        target_catalog  = catalog_for_alias[alias_name]

        unless target_catalog
          Log.error "Unknown alias '#{alias_name}' in target '#{ref_str}'",
            file: source_catalog.filename
          valid = false
          next
        end

        unless target_catalog.includes_component_id?(component_id)
          Log.error "Unknown component '#{component_id}' in #{target_catalog.filename} (alias '#{alias_name}')",
            file: source_catalog.filename
          valid = false
        end
      end
    end
    valid
  end
end
