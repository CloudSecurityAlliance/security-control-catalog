class AllowedValuesValidator
  def initialize(content, locations, component_ids: nil)
    @content       = content
    @locations     = locations
    @component_ids = component_ids
  end

  def validate
    valid = true
    valid = false unless validate_prop_values
    valid = false unless validate_applicability_values
    valid = false unless validate_applicability_control_refs
    valid
  end

  private

  attr_reader :content, :locations

  def validate_prop_values
    return true unless content['prop_definitions']&.any?

    prop_defs = content['prop_definitions'].each_with_object({}) do |defn, h|
      h[defn['key']] = defn
    end

    valid = true
    components_loc = child_loc(locations, 'components')
    (content['components'] || []).each_with_index do |component, i|
      valid = false unless validate_component_props(component, child_loc(components_loc, i), prop_defs)
    end
    valid
  end

  def validate_component_props(component, loc, prop_defs)
    valid = true
    props_loc = child_loc(loc, 'props')

    (component['props'] || {}).each do |key, value|
      key_loc = child_loc(props_loc, key) || props_loc || loc

      unless prop_defs.key?(key)
        log_with_chain("Unknown prop key '#{key}'", key_loc)
        valid = false
        next
      end

      defn = prop_defs[key]
      if defn['value_type'] == 'boolean'
        unless value == true || value == false
          log_with_chain("Prop '#{key}' must be boolean but got '#{value}'", key_loc)
          valid = false
        end
      elsif defn['allowed_values']
        Array(defn['value_type'] == 'string[]' ? value : [value]).each do |v|
          next if defn['allowed_values'].include?(v.to_s)
          log_with_chain("Invalid value '#{v}' for prop '#{key}' (allowed: #{defn['allowed_values'].join(', ')})", key_loc)
          valid = false
        end
      end
    end

    nested_loc = child_loc(loc, 'components')
    (component['components'] || []).each_with_index do |child, i|
      valid = false unless validate_component_props(child, child_loc(nested_loc, i), prop_defs)
    end

    valid
  end

  def validate_applicability_control_refs
    return true unless @component_ids
    return true unless content['applicability']&.any?

    valid = true
    app_loc = child_loc(locations, 'applicability')

    content['applicability'].each_with_index do |dim, dim_i|
      cats_loc = child_loc(child_loc(app_loc, dim_i), 'categories')

      (dim['categories'] || []).each_with_index do |cat, cat_i|
        vals_loc = child_loc(child_loc(cats_loc, cat_i), 'values')

        (cat['values'] || []).each_with_index do |entry, entry_i|
          ref = entry['control_id']
          next unless ref
          next if @component_ids.include?(ref)

          control_loc = child_loc(child_loc(vals_loc, entry_i), 'control_id') || child_loc(vals_loc, entry_i)
          log_with_chain(
            "Unknown control reference '#{ref}' in applicability dimension '#{dim['dimension']}'",
            control_loc
          )
          valid = false
        end
      end
    end
    valid
  end

  def validate_applicability_values
    return true unless content['applicability']&.any?

    valid = true
    app_loc = child_loc(locations, 'applicability')

    content['applicability'].each_with_index do |dim, dim_i|
      dim_loc  = child_loc(app_loc, dim_i)
      cats_loc = child_loc(dim_loc, 'categories')

      (dim['categories'] || []).each_with_index do |cat, cat_i|
        vals_loc = child_loc(child_loc(cats_loc, cat_i), 'values')

        (cat['values'] || []).each_with_index do |entry, entry_i|
          entry_loc = child_loc(vals_loc, entry_i)
          val_loc   = child_loc(entry_loc, 'value') || entry_loc
          v = entry['value']

          if dim['value_type'] == 'boolean'
            unless v == true || v == false
              log_with_chain(
                "Control '#{entry['control_id']}': value must be boolean but got '#{v}'" \
                " for dimension '#{dim['dimension']}'",
                val_loc
              )
              valid = false
            end
          elsif dim['allowed_values']&.any?
            Array(dim['value_type'] == 'string[]' ? v : [v]).each do |s|
              next if dim['allowed_values'].include?(s.to_s)
              log_with_chain(
                "Control '#{entry['control_id']}': invalid value '#{s}'" \
                " for dimension '#{dim['dimension']}'" \
                " (allowed: #{dim['allowed_values'].join(', ')})",
                val_loc
              )
              valid = false
            end
          end
        end
      end
    end

    valid
  end

  def child_loc(loc, key)
    loc&.[](:children)&.[](key)
  end

  def log_with_chain(message, loc)
    return Workflow.logger.error(message) unless loc
    Workflow.logger.error(message, file: loc[:file], line: loc[:line], col: loc[:column])
    (loc[:chain] || []).each do |frame|
      Workflow.logger.error("  included from", file: frame[:file], line: frame[:line], col: frame[:column])
    end
  end
end
