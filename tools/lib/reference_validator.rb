class ReferenceValidator
  def initialize(catalog)
    @catalog   = catalog
    @content   = catalog.content
    @locations = catalog.locations
  end

  def validate
    valid = true
    valid = false unless validate_questionnaire_refs
    valid = false unless validate_questionnaire_unique_ids
    valid = false unless validate_guidelines_refs('auditing_guidelines')
    valid = false unless validate_guidelines_refs('implementation_guidelines')
    valid = false unless validate_guidelines_actors('auditing_guidelines')
    valid = false unless validate_guidelines_actors('implementation_guidelines')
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

    (aq['questions'] || []).each_with_index do |question, index|
      next unless question['control_id']
      ref_loc = child_loc(child_loc(questions_loc, index), 'control_id')
      valid = false unless check_ref(question['control_id'], ref_loc)
    end
    valid
  end

  def validate_questionnaire_unique_ids
    aq = content['assessment_questionnaire']
    return true unless aq

    seen  = {}
    valid = true
    questions_loc = child_loc(child_loc(locations, 'assessment_questionnaire'), 'questions')

    (aq['questions'] || []).each_with_index do |question, index|
      id = question['id']
      next unless id
      id_loc = child_loc(child_loc(questions_loc, index), 'id')
      if seen[id]
        Workflow.logger.log_with_chain("Duplicate question id '#{id}'", id_loc)
        first_loc = seen[id]
        Workflow.logger.error("  first seen here", file: first_loc[:file], line: first_loc[:line], col: first_loc[:column])
        valid = false
      else
        seen[id] = id_loc
      end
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

  def validate_guidelines_actors(field)
    gl = content[field]
    return true unless gl

    actors = gl['actors'] || []
    return true if actors.empty?

    valid_labels = actors.map { |a| a['label'] }.compact.to_set
    valid = true
    guidelines_loc = child_loc(child_loc(locations, field), 'guidelines')

    (gl['guidelines'] || []).each_with_index do |g, g_i|
      entries_loc = child_loc(child_loc(guidelines_loc, g_i), 'entries')
      (g['entries'] || []).each_with_index do |entry, e_i|
        next unless entry['actor']
        actor_loc = child_loc(child_loc(entries_loc, e_i), 'actor')
        unless valid_labels.include?(entry['actor'])
          Workflow.logger.log_with_chain(
            "Unknown actor '#{entry['actor']}' in #{field} (allowed: #{valid_labels.to_a.sort.join(', ')})",
            actor_loc
          )
          valid = false
        end
      end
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
    if catalog.includes_component_id?(ref_str)
      true
    else
      Workflow.logger.log_with_chain("Unknown control reference '#{ref_str}'", loc)
      false
    end
  end

  def child_loc(loc, key)
    loc&.[](:children)&.[](key)
  end
end
