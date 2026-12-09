require 'spec_helper'

RSpec.describe CSA::StructureValidator do
  around(:each) do |example|
    Dir.mktmpdir do |dir|
      @dir = dir
      example.run
    end
  end

  def write_yaml(filename, content_hash)
    path = File.join(@dir, filename)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, content_hash.to_yaml)
    path
  end

  def make_catalog(content_hash)
    path    = write_yaml('catalog.yaml', content_hash)
    catalog = Catalog.new(path, organization: 'cloudsecurityalliance.org', name: 'ccm', version: '1.0')
    catalog.load
    catalog
  end

  def validator_for(content_hash)
    CSA::StructureValidator.new(make_catalog(content_hash))
  end

  def domain(id, title: "#{id} Domain", controls: [])
    { 'id' => id, 'class' => 'domain', 'title' => title, 'components' => controls }
  end

  def control(id, title: 'A Title', content: 'Some content.')
    { 'id' => id, 'class' => 'control', 'title' => title, 'content' => content }
  end

  def question(id, control_id:, body: 'Does it?')
    { 'id' => id, 'control_id' => control_id, 'body' => body }
  end

  def base_content(components: [domain('AIS', controls: [control('AIS-01')])], **extra)
    {
      'name'          => 'Test',
      'acronym'       => 'T',
      'version'       => '1.0',
      'url'           => 'https://example.com',
      'documentation' => [],
      'components'    => components
    }.merge(extra)
  end

  describe '#validate' do

    # ── happy path ─────────────────────────────────────────────────────────────

    it 'returns true for a well-formed catalog' do
      content = base_content(
        components: [
          domain('AIS', controls: [control('AIS-01'), control('AIS-02')]),
          domain('BCR', controls: [control('BCR-01')]),
        ],
        'assessment_questionnaire' => { 'questions' => [
          question('AIS-01.1', control_id: 'AIS-01'),
          question('AIS-01.2', control_id: 'AIS-01'),
          question('AIS-02.1', control_id: 'AIS-02'),
          question('BCR-01.1', control_id: 'BCR-01'),
        ]}
      )
      expect(validator_for(content).validate).to be true
    end

    it 'accepts domain ids with an ampersand (e.g. A&A, I&S)' do
      content = base_content(
        components: [
          domain('A&A', controls: [control('A&A-01')]),
          domain('I&S', controls: [control('I&S-01')]),
        ]
      )
      expect(validator_for(content).validate).to be true
    end

    # ── top-level component class ──────────────────────────────────────────────

    context 'top-level component class' do
      it 'returns false when a top-level component is not a domain' do
        content = base_content(components: [control('AIS-01')])
        expect(validator_for(content).validate).to be false
      end

      it 'logs the unexpected class' do
        content = base_content(components: [control('AIS-01')])
        expect(Workflow.logger).to receive(:log_with_chain).with(/must have class 'domain'/, anything)
        validator_for(content).validate
      end
    end

    # ── domain id format ───────────────────────────────────────────────────────

    context 'domain id format' do
      it 'returns false for a lowercase domain id' do
        content = base_content(components: [domain('ais', controls: [control('ais-01')])])
        expect(validator_for(content).validate).to be false
      end

      it 'returns false for a domain id longer than four letters' do
        content = base_content(components: [domain('TOOLONG', controls: [])])
        expect(validator_for(content).validate).to be false
      end

      it 'logs the format violation' do
        content = base_content(components: [domain('bad!', controls: [control('AIS-01')])])
        expect(Workflow.logger).to receive(:log_with_chain).with(/Domain id 'bad!'.*pattern/, anything)
        validator_for(content).validate
      end
    end

    # ── domain title ───────────────────────────────────────────────────────────

    context 'domain title' do
      it 'returns false when a domain title is empty' do
        content = base_content(components: [domain('AIS', title: '', controls: [control('AIS-01')])])
        expect(validator_for(content).validate).to be false
      end

      it 'returns false when a domain title is only whitespace' do
        content = base_content(components: [domain('AIS', title: '   ', controls: [control('AIS-01')])])
        expect(validator_for(content).validate).to be false
      end

      it 'logs the blank title' do
        content = base_content(components: [domain('AIS', title: '', controls: [control('AIS-01')])])
        expect(Workflow.logger).to receive(:log_with_chain).with(/Domain 'AIS'.*blank.*title/, anything)
        validator_for(content).validate
      end
    end

    # ── domain must have controls ──────────────────────────────────────────────

    context 'domain must have at least one control' do
      it 'returns false for an empty domain' do
        content = base_content(components: [domain('AIS', controls: [])])
        expect(validator_for(content).validate).to be false
      end

      it 'logs the empty domain' do
        content = base_content(components: [domain('AIS', controls: [])])
        expect(Workflow.logger).to receive(:log_with_chain).with(/Domain 'AIS' has no controls/, anything)
        validator_for(content).validate
      end
    end

    # ── control class ──────────────────────────────────────────────────────────

    context 'control class' do
      it 'returns false when a child of a domain has class domain instead of control' do
        non_control = { 'id' => 'AIS-01', 'class' => 'domain', 'title' => 'Oops', 'components' => [] }
        content     = base_content(components: [domain('AIS', controls: [non_control])])
        expect(validator_for(content).validate).to be false
      end

      it 'logs the unexpected class' do
        non_control = { 'id' => 'AIS-01', 'class' => 'domain', 'title' => 'Oops', 'components' => [] }
        content     = base_content(components: [domain('AIS', controls: [non_control])])
        expect(Workflow.logger).to receive(:log_with_chain).with(/must have class 'control'/, anything)
        validator_for(content).validate
      end
    end

    # ── control id format ──────────────────────────────────────────────────────

    context 'control id format' do
      it 'returns false when the control id has no dash' do
        content = base_content(components: [domain('AIS', controls: [control('AIS01')])])
        expect(validator_for(content).validate).to be false
      end

      it 'returns false when the control id uses a single-digit number' do
        content = base_content(components: [domain('AIS', controls: [control('AIS-1')])])
        expect(validator_for(content).validate).to be false
      end

      it 'logs the format violation' do
        content = base_content(components: [domain('AIS', controls: [control('AIS01')])])
        expect(Workflow.logger).to receive(:log_with_chain).with(/Control id 'AIS01'.*pattern/, anything)
        validator_for(content).validate
      end
    end

    # ── control id prefix matches parent domain ────────────────────────────────

    context 'control id prefix' do
      it 'returns false when the control id prefix does not match the parent domain' do
        content = base_content(components: [domain('AIS', controls: [control('BCR-01')])])
        expect(validator_for(content).validate).to be false
      end

      it 'logs the prefix mismatch' do
        content = base_content(components: [domain('AIS', controls: [control('BCR-01')])])
        expect(Workflow.logger).to receive(:log_with_chain).with(/prefix 'BCR'.*domain 'AIS'/, anything)
        validator_for(content).validate
      end
    end

    # ── controls must be leaf nodes ────────────────────────────────────────────

    context 'controls must be leaf nodes' do
      it 'returns false when a control has nested components' do
        nested  = control('AIS-01').merge('components' => [control('AIS-02')])
        content = base_content(components: [domain('AIS', controls: [nested])])
        expect(validator_for(content).validate).to be false
      end

      it 'logs the nesting violation' do
        nested  = control('AIS-01').merge('components' => [control('AIS-02')])
        content = base_content(components: [domain('AIS', controls: [nested])])
        expect(Workflow.logger).to receive(:log_with_chain).with(/'AIS-01'.*leaf node/, anything)
        validator_for(content).validate
      end
    end

    # ── control title ──────────────────────────────────────────────────────────

    context 'control title' do
      it 'returns false when a control title is empty' do
        content = base_content(components: [domain('AIS', controls: [control('AIS-01', title: '')])])
        expect(validator_for(content).validate).to be false
      end

      it 'returns false when a control title is only whitespace' do
        content = base_content(components: [domain('AIS', controls: [control('AIS-01', title: '   ')])])
        expect(validator_for(content).validate).to be false
      end

      it 'logs the blank title' do
        content = base_content(components: [domain('AIS', controls: [control('AIS-01', title: '')])])
        expect(Workflow.logger).to receive(:log_with_chain).with(/'AIS-01'.*blank.*title/, anything)
        validator_for(content).validate
      end
    end

    # ── control specification ──────────────────────────────────────────────────

    context 'control specification' do
      it 'returns false when control content is empty' do
        content = base_content(components: [domain('AIS', controls: [control('AIS-01', content: '')])])
        expect(validator_for(content).validate).to be false
      end

      it 'returns false when control content is only whitespace' do
        content = base_content(components: [domain('AIS', controls: [control('AIS-01', content: '  ')])])
        expect(validator_for(content).validate).to be false
      end

      it 'logs the blank specification' do
        content = base_content(components: [domain('AIS', controls: [control('AIS-01', content: '')])])
        expect(Workflow.logger).to receive(:log_with_chain).with(/'AIS-01'.*blank.*specification/, anything)
        validator_for(content).validate
      end
    end

    # ── questionnaire ──────────────────────────────────────────────────────────

    context 'questionnaire' do
      it 'returns true when there is no assessment_questionnaire' do
        expect(validator_for(base_content).validate).to be true
      end

      it 'returns true for a valid questionnaire' do
        content = base_content(
          'assessment_questionnaire' => { 'questions' => [
            question('AIS-01.1', control_id: 'AIS-01'),
            question('AIS-01.2', control_id: 'AIS-01'),
          ]}
        )
        expect(validator_for(content).validate).to be true
      end

      it 'returns false when a question id does not match the expected pattern' do
        content = base_content(
          'assessment_questionnaire' => { 'questions' => [question('BADID', control_id: 'AIS-01')] }
        )
        expect(validator_for(content).validate).to be false
      end

      it 'logs the pattern violation for a malformed question id' do
        content = base_content(
          'assessment_questionnaire' => { 'questions' => [question('BADID', control_id: 'AIS-01')] }
        )
        expect(Workflow.logger).to receive(:log_with_chain).with(/Question id 'BADID'.*pattern/, anything)
        validator_for(content).validate
      end

      it 'returns false when the control_id does not match the question id prefix' do
        content = base_content(
          'assessment_questionnaire' => { 'questions' => [question('AIS-01.1', control_id: 'BCR-01')] }
        )
        expect(validator_for(content).validate).to be false
      end

      it 'logs the control_id mismatch' do
        content = base_content(
          'assessment_questionnaire' => { 'questions' => [question('AIS-01.1', control_id: 'BCR-01')] }
        )
        expect(Workflow.logger).to receive(:log_with_chain).with(/control_id 'BCR-01'.*prefix 'AIS-01'/, anything)
        validator_for(content).validate
      end

      it 'returns false when question numbers skip (gap in sequence)' do
        content = base_content(
          'assessment_questionnaire' => { 'questions' => [
            question('AIS-01.1', control_id: 'AIS-01'),
            question('AIS-01.3', control_id: 'AIS-01'), # gap: .2 missing
          ]}
        )
        expect(validator_for(content).validate).to be false
      end

      it 'logs the sequence gap' do
        content = base_content(
          'assessment_questionnaire' => { 'questions' => [
            question('AIS-01.1', control_id: 'AIS-01'),
            question('AIS-01.3', control_id: 'AIS-01'),
          ]}
        )
        expect(Workflow.logger).to receive(:log_with_chain).with(/gap or duplicate/, anything)
        validator_for(content).validate
      end

      it 'returns false when question numbers repeat (duplicate sequence number)' do
        content = base_content(
          'assessment_questionnaire' => { 'questions' => [
            question('AIS-01.1', control_id: 'AIS-01'),
            question('AIS-01.1', control_id: 'AIS-01'), # duplicate .1
          ]}
        )
        # duplicate id is caught by ReferenceValidator, duplicate number by StructureValidator
        expect(validator_for(content).validate).to be false
      end

      it 'emits a warning (not an error) when a control has no questions' do
        content = base_content(
          components: [domain('AIS', controls: [control('AIS-01'), control('AIS-02')])],
          'assessment_questionnaire' => { 'questions' => [
            question('AIS-01.1', control_id: 'AIS-01'),
          ]}
        )
        expect(Workflow.logger).to receive(:warning).with(/AIS-02.*no questionnaire questions/)
        expect(validator_for(content).validate).to be true
      end
    end

    # ── file references ────────────────────────────────────────────────────────

    context 'file references' do
      it 'returns true when documentation has no file entries' do
        expect(validator_for(base_content('documentation' => [])).validate).to be true
      end

      it 'returns true when a referenced image file exists' do
        FileUtils.touch(File.join(@dir, 'logo.png'))
        content = base_content('documentation' => [{ 'label' => 'logo', 'content' => 'logo.png' }])
        expect(validator_for(content).validate).to be true
      end

      it 'returns false when a referenced image file is missing' do
        content = base_content('documentation' => [{ 'label' => 'logo', 'content' => 'missing.png' }])
        expect(validator_for(content).validate).to be false
      end

      it 'logs the missing file path' do
        content = base_content('documentation' => [{ 'label' => 'logo', 'content' => 'missing.png' }])
        expect(Workflow.logger).to receive(:log_with_chain).with(/missing\.png/, anything)
        validator_for(content).validate
      end

      it 'skips documentation entries whose content is prose, not a file path' do
        content = base_content(
          'documentation' => [{ 'label' => 'intro', 'content' => '# Introduction\n\nSome text.' }]
        )
        expect(validator_for(content).validate).to be true
      end

      it 'checks all supported image extensions' do
        %w[png jpg jpeg gif svg pdf].each do |ext|
          content = base_content('documentation' => [{ 'label' => 'img', 'content' => "file.#{ext}" }])
          expect(validator_for(content).validate).to be(false),
            "expected false for missing .#{ext} file"
        end
      end
    end

  end
end
