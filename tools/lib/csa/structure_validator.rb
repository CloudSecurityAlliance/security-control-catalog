module CSA
  class StructureValidator
    DOMAIN_ID_PATTERN   = /\A[A-Z]{1,4}(?:&[A-Z]{1,4})?\z/
    CONTROL_ID_PATTERN  = /\A([A-Z]{1,4}(?:&[A-Z]{1,4})?)-(\d{2})\z/
    QUESTION_ID_PATTERN = /\A([A-Z]{1,4}(?:&[A-Z]{1,4})?-\d{2})\.(\d+)\z/

    def initialize(catalog)
      @catalog   = catalog
      @content   = catalog.content
      @locations = catalog.locations
      @dirname   = File.dirname(catalog.filename)
    end

    def validate
      valid = true
      valid = false unless validate_component_structure
      valid = false unless validate_questionnaire_structure
      valid = false unless validate_file_references
      valid
    end

    private

    attr_reader :content, :locations, :dirname

    # ── 1. Component structure ────────────────────────────────────────────

    def validate_component_structure
      valid = true
      components_loc = child_loc(locations, 'components')

      (content['components'] || []).each_with_index do |domain, domain_i|
        domain_loc  = child_loc(components_loc, domain_i)
        domain_id   = domain['id']
        domain_title = domain['title']

        unless domain['class'] == 'domain'
          Workflow.logger.log_with_chain(
            "Top-level component '#{domain_id}' must have class 'domain', got '#{domain['class']}'",
            child_loc(domain_loc, 'class') || domain_loc
          )
          valid = false
        end

        unless DOMAIN_ID_PATTERN.match?(domain_id.to_s)
          Workflow.logger.log_with_chain(
            "Domain id '#{domain_id}' does not match expected pattern (e.g. 'AIS', 'A&A')",
            child_loc(domain_loc, 'id') || domain_loc
          )
          valid = false
        end

        if domain_title.nil? || domain_title.strip.empty?
          Workflow.logger.log_with_chain(
            "Domain '#{domain_id}' has a blank or missing title",
            child_loc(domain_loc, 'title') || domain_loc
          )
          valid = false
        end

        controls = domain['components'] || []
        if controls.empty?
          Workflow.logger.log_with_chain("Domain '#{domain_id}' has no controls", domain_loc)
          valid = false
        end

        controls_loc = child_loc(domain_loc, 'components')
        controls.each_with_index do |control, control_i|
          valid = false unless validate_control(control, domain_id, child_loc(controls_loc, control_i))
        end
      end

      valid
    end

    def validate_control(control, domain_id, control_loc)
      valid      = true
      control_id = control['id']

      unless control['class'] == 'control'
        Workflow.logger.log_with_chain(
          "Component '#{control_id}' inside domain '#{domain_id}' must have class 'control'," \
          " got '#{control['class']}'",
          child_loc(control_loc, 'class') || control_loc
        )
        valid = false
      end

      if control_id
        if (m = CONTROL_ID_PATTERN.match(control_id))
          unless m[1] == domain_id
            Workflow.logger.log_with_chain(
              "Control id '#{control_id}' prefix '#{m[1]}' does not match parent domain '#{domain_id}'",
              child_loc(control_loc, 'id') || control_loc
            )
            valid = false
          end
        else
          Workflow.logger.log_with_chain(
            "Control id '#{control_id}' does not match expected pattern (e.g. 'AIS-01')",
            child_loc(control_loc, 'id') || control_loc
          )
          valid = false
        end
      end

      if (control['components'] || []).any?
        Workflow.logger.log_with_chain(
          "Control '#{control_id}' must be a leaf node but has nested components",
          child_loc(control_loc, 'components') || control_loc
        )
        valid = false
      end

      title = control['title']
      if title.nil? || title.strip.empty?
        Workflow.logger.log_with_chain(
          "Control '#{control_id}' has a blank or missing title",
          child_loc(control_loc, 'title') || control_loc
        )
        valid = false
      end

      spec = control['content']
      if spec.nil? || spec.strip.empty?
        Workflow.logger.log_with_chain(
          "Control '#{control_id}' has a blank or missing specification",
          child_loc(control_loc, 'content') || control_loc
        )
        valid = false
      end

      valid
    end

    # ── 2. Questionnaire structure ────────────────────────────────────────

    def validate_questionnaire_structure
      aq = content['assessment_questionnaire']
      return true unless aq

      valid = true
      questions_loc        = child_loc(child_loc(locations, 'assessment_questionnaire'), 'questions')
      questions_by_control = Hash.new { |h, k| h[k] = [] }

      (aq['questions'] || []).each_with_index do |question, i|
        q_loc   = child_loc(questions_loc, i)
        q_id    = question['id']
        ctrl_id = question['control_id']

        next unless q_id

        m = QUESTION_ID_PATTERN.match(q_id)
        unless m
          Workflow.logger.log_with_chain(
            "Question id '#{q_id}' does not match expected pattern (e.g. 'AIS-01.1')",
            child_loc(q_loc, 'id') || q_loc
          )
          valid = false
          next
        end

        id_prefix = m[1]
        if ctrl_id && ctrl_id != id_prefix
          Workflow.logger.log_with_chain(
            "Question '#{q_id}': control_id '#{ctrl_id}' does not match id prefix '#{id_prefix}'",
            child_loc(q_loc, 'control_id') || q_loc
          )
          valid = false
        end

        questions_by_control[ctrl_id || id_prefix] << [m[2].to_i, q_id, q_loc]
      end

      questions_by_control.each do |ctrl_id, entries|
        entries.sort_by { |num, _q_id, _loc| num }.each_with_index do |(num, q_id, q_loc), idx|
          expected = idx + 1
          next if num == expected
          Workflow.logger.log_with_chain(
            "Question '#{q_id}': expected number #{expected} for control '#{ctrl_id}', got #{num}" \
            " (gap or duplicate in question sequence)",
            q_loc
          )
          valid = false
        end
      end

      controls_with_questions = questions_by_control.keys.to_set
      (content['components'] || []).each do |domain|
        (domain['components'] || []).each do |control|
          ctrl_id = control['id']
          next if ctrl_id.nil? || controls_with_questions.include?(ctrl_id)
          Workflow.logger.warning("Control '#{ctrl_id}' has no questionnaire questions")
        end
      end

      valid
    end

    # ── 3. File references ────────────────────────────────────────────────

    def validate_file_references
      valid   = true
      doc_loc = child_loc(locations, 'documentation')

      (content['documentation'] || []).each_with_index do |entry, i|
        label = entry['label']
        path  = entry['content']
        next unless path.is_a?(String) && path.match?(/\.(png|jpg|jpeg|gif|svg|pdf)\z/i)

        full_path = File.join(dirname, path)
        next if File.exist?(full_path)

        Workflow.logger.log_with_chain(
          "Documentation '#{label}': file not found at #{full_path}",
          child_loc(child_loc(doc_loc, i), 'content') || child_loc(doc_loc, i)
        )
        valid = false
      end

      valid
    end

    def child_loc(loc, key)
      loc&.[](:children)&.[](key)
    end
  end
end
