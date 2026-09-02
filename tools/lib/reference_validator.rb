class ReferenceValidator
  def initialize(catalog)
    @catalog   = catalog
    @content   = catalog.content
    @locations = catalog.locations
  end

  def validate
    valid = true
    valid = false unless validate_questionnaire_refs
    valid = false unless validate_guidelines_refs('auditing_guidelines')
    valid = false unless validate_guidelines_refs('implementation_guidelines')
    valid = false unless validate_mapping_sources
    valid
  end

  private

  attr_reader :catalog, :content, :locations

  def validate_questionnaire_refs
    aq = content['assessment_questionnaire']
    return true unless aq

    valid = true
    questions_loc = child_loc(child_loc(locations, 'assessment_questionnaire'), 'questions')

    (aq['questions'] || []).each_with_index do |q, i|
      next unless q['control_id']
      ref_loc = child_loc(child_loc(questions_loc, i), 'control_id')
      valid = false unless check_ref(q['control_id'], ref_loc)
    end
    valid
  end

  def validate_guidelines_refs(field)
    gl = content[field]
    return true unless gl

    valid = true
    guidelines_loc = child_loc(child_loc(locations, field), 'guidelines')

    (gl['guidelines'] || []).each_with_index do |g, i|
      next unless g['control_id']
      ref_loc = child_loc(child_loc(guidelines_loc, i), 'control_id')
      valid = false unless check_ref(g['control_id'], ref_loc)
    end
    valid
  end

  def validate_mapping_sources
    return true unless content['mappings']

    valid = true
    mappings_loc = child_loc(locations, 'mappings')

    content['mappings'].each_with_index do |mapping_set, ms_i|
      entries_loc = child_loc(child_loc(mappings_loc, ms_i), 'entries')

      (mapping_set['entries'] || []).each_with_index do |entry, e_i|
        sources_loc = child_loc(child_loc(entries_loc, e_i), 'sources')

        (entry['sources'] || []).each_with_index do |ref_str, r_i|
          ref_loc = child_loc(sources_loc, r_i)
          valid = false unless check_ref(ref_str, ref_loc)
        end
      end
    end
    valid
  end

  def check_ref(ref_str, loc)
    ref = Reference.parse(ref_str)
    # Full refs pointing to another catalog are validated by CatalogList, not here.
    return true if ref.full? && !ref.same_catalog?(catalog)
    return true if ref.resolve?(catalog)

    log_with_chain("Unknown control reference '#{ref}'", loc)
    false
  end

  def child_loc(loc, key)
    loc&.[](:children)&.[](key)
  end

  def log_with_chain(message, loc)
    return Log.error(message) unless loc
    Log.error(message, file: loc[:file], line: loc[:line], col: loc[:column])
    (loc[:chain] || []).each do |frame|
      Log.error("  included from", file: frame[:file], line: frame[:line], col: frame[:column])
    end
  end
end
