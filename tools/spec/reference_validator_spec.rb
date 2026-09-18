require 'spec_helper'

RSpec.describe ReferenceValidator do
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

  def control(id)
    { 'id' => id, 'class' => 'control', 'title' => id }
  end

  def make_catalog(content_hash)
    path    = write_yaml('catalog.yaml', content_hash)
    catalog = Catalog.new(path, organization: 'test.org', name: 'test', version: '1.0')
    catalog.load
    catalog
  end

  def validator_for(content_hash)
    ReferenceValidator.new(make_catalog(content_hash))
  end

  def base_content(components: [], **extra)
    {
      'name'       => 'Test',
      'acronym'    => 'T',
      'version'    => '1.0',
      'url'        => 'https://example.com',
      'components' => components
    }.merge(extra)
  end

  # ── no cross-references ──────────────────────────────────────────────────────

  describe '#validate' do
    it 'returns true for a catalog with no questionnaire, guidelines, or mappings' do
      validator = validator_for(base_content)
      expect(validator.validate).to be true
    end

    # ── questionnaire references ───────────────────────────────────────────────

    context 'assessment_questionnaire references' do
      it 'returns true when all control_ids exist in the catalog' do
        content = base_content(
          components: [control('A-01')],
          'assessment_questionnaire' => {
            'questions' => [{ 'control_id' => 'A-01', 'question' => 'Does it?' }]
          }
        )
        expect(validator_for(content).validate).to be true
      end

      it 'returns false when a control_id does not exist' do
        content = base_content(
          'assessment_questionnaire' => {
            'questions' => [{ 'control_id' => 'MISSING', 'question' => 'Does it?' }]
          }
        )
        expect(validator_for(content).validate).to be false
      end

      it 'calls log_with_chain for an unknown control_id' do
        content = base_content(
          'assessment_questionnaire' => {
            'questions' => [{ 'control_id' => 'MISSING', 'question' => 'Does it?' }]
          }
        )
        expect(Workflow.logger).to receive(:log_with_chain).with(/Unknown control reference 'MISSING'/, anything)
        validator_for(content).validate
      end

      it 'skips questions without a control_id' do
        content = base_content(
          'assessment_questionnaire' => {
            'questions' => [{ 'question' => 'General question without a control?' }]
          }
        )
        expect(validator_for(content).validate).to be true
      end
    end

    context 'assessment_questionnaire unique ids' do
      it 'returns true when all question ids are unique' do
        content = base_content(
          components: [control('A-01')],
          'assessment_questionnaire' => {
            'questions' => [
              { 'id' => 'A-01.1', 'control_id' => 'A-01', 'body' => 'First?' },
              { 'id' => 'A-01.2', 'control_id' => 'A-01', 'body' => 'Second?' }
            ]
          }
        )
        expect(validator_for(content).validate).to be true
      end

      it 'returns false when a question id is duplicated' do
        content = base_content(
          components: [control('A-01')],
          'assessment_questionnaire' => {
            'questions' => [
              { 'id' => 'A-01.1', 'control_id' => 'A-01', 'body' => 'First?' },
              { 'id' => 'A-01.1', 'control_id' => 'A-01', 'body' => 'Duplicate?' }
            ]
          }
        )
        expect(validator_for(content).validate).to be false
      end

      it 'calls log_with_chain naming the duplicate question id' do
        content = base_content(
          components: [control('A-01')],
          'assessment_questionnaire' => {
            'questions' => [
              { 'id' => 'A-01.1', 'control_id' => 'A-01', 'body' => 'First?' },
              { 'id' => 'A-01.1', 'control_id' => 'A-01', 'body' => 'Duplicate?' }
            ]
          }
        )
        expect(Workflow.logger).to receive(:log_with_chain).with(/Duplicate question id 'A-01\.1'/, anything)
        validator_for(content).validate
      end

      it 'skips questions without an id' do
        content = base_content(
          'assessment_questionnaire' => {
            'questions' => [
              { 'body' => 'No id here?' },
              { 'body' => 'Also no id?' }
            ]
          }
        )
        expect(validator_for(content).validate).to be true
      end
    end

    # ── guidelines references ──────────────────────────────────────────────────

    context 'auditing_guidelines references' do
      it 'returns true when all control_ids exist in the catalog' do
        content = base_content(
          components: [control('A-01')],
          'auditing_guidelines' => {
            'guidelines' => [{ 'control_id' => 'A-01', 'guideline' => 'Check this.' }]
          }
        )
        expect(validator_for(content).validate).to be true
      end

      it 'returns false when a guidelines control_id is missing' do
        content = base_content(
          'auditing_guidelines' => {
            'guidelines' => [{ 'control_id' => 'MISSING', 'guideline' => 'Check this.' }]
          }
        )
        expect(validator_for(content).validate).to be false
      end

      it 'calls log_with_chain for an unknown auditing guideline control_id' do
        content = base_content(
          'auditing_guidelines' => {
            'guidelines' => [{ 'control_id' => 'MISSING', 'guideline' => 'Check this.' }]
          }
        )
        expect(Workflow.logger).to receive(:log_with_chain).with(/Unknown control reference 'MISSING'/, anything)
        validator_for(content).validate
      end
    end

    context 'implementation_guidelines references' do
      it 'returns false when an implementation_guidelines control_id is missing' do
        content = base_content(
          'implementation_guidelines' => {
            'guidelines' => [{ 'control_id' => 'MISSING', 'guideline' => 'Implement this.' }]
          }
        )
        expect(validator_for(content).validate).to be false
      end

      it 'calls log_with_chain for an unknown implementation guideline control_id' do
        content = base_content(
          'implementation_guidelines' => {
            'guidelines' => [{ 'control_id' => 'MISSING', 'guideline' => 'Implement this.' }]
          }
        )
        expect(Workflow.logger).to receive(:log_with_chain).with(/Unknown control reference 'MISSING'/, anything)
        validator_for(content).validate
      end
    end

    # ── actor label references ─────────────────────────────────────────────────

    context 'actor label references' do
      def guidelines_with_actors(actors:, entries:)
        {
          'actors'     => actors,
          'guidelines' => [{ 'control_id' => 'A-01', 'entries' => entries }]
        }
      end

      def actor_entry(label)
        { 'actor' => label, 'content' => 'Some guidance.' }
      end

      it 'returns true when all actor labels match the declared actors' do
        content = base_content(
          components: [control('A-01')],
          'auditing_guidelines' => guidelines_with_actors(
            actors:  [{ 'label' => 'csp', 'name' => 'Cloud Service Provider' }],
            entries: [actor_entry('csp')]
          )
        )
        expect(validator_for(content).validate).to be true
      end

      it 'returns false when an actor label is not declared' do
        content = base_content(
          components: [control('A-01')],
          'auditing_guidelines' => guidelines_with_actors(
            actors:  [{ 'label' => 'csp', 'name' => 'Cloud Service Provider' }],
            entries: [actor_entry('cps')]
          )
        )
        expect(validator_for(content).validate).to be false
      end

      it 'calls log_with_chain naming the unknown actor label' do
        content = base_content(
          components: [control('A-01')],
          'auditing_guidelines' => guidelines_with_actors(
            actors:  [{ 'label' => 'csp', 'name' => 'Cloud Service Provider' }],
            entries: [actor_entry('cps')]
          )
        )
        expect(Workflow.logger).to receive(:log_with_chain).with(/Unknown actor 'cps'/, anything)
        validator_for(content).validate
      end

      it 'returns true when guidelines have no actors declared' do
        content = base_content(
          components: [control('A-01')],
          'auditing_guidelines' => guidelines_with_actors(
            actors:  [],
            entries: [actor_entry('anyone')]
          )
        )
        expect(validator_for(content).validate).to be true
      end

      it 'validates actor labels in implementation_guidelines as well' do
        content = base_content(
          components: [control('A-01')],
          'implementation_guidelines' => guidelines_with_actors(
            actors:  [{ 'label' => 'csc', 'name' => 'Cloud Service Customer' }],
            entries: [actor_entry('typo')]
          )
        )
        expect(validator_for(content).validate).to be false
      end
    end

    # ── mapping source references ──────────────────────────────────────────────

    context 'mapping source references' do
      it 'returns true when all mapping source ids exist in the catalog' do
        content = base_content(
          components: [control('A-01')],
          'mappings' => [{
            'target_resource' => '/catalogs/other.org/other/1/catalog.yaml',
            'entries' => [{ 'sources' => ['A-01'], 'targets' => [], 'gap_level' => 'Full Gap' }]
          }]
        )
        expect(validator_for(content).validate).to be true
      end

      it 'returns false when a mapping source id does not exist' do
        content = base_content(
          'mappings' => [{
            'target_resource' => '/catalogs/other.org/other/1/catalog.yaml',
            'entries' => [{ 'sources' => ['MISSING'], 'targets' => [], 'gap_level' => 'Full Gap' }]
          }]
        )
        expect(validator_for(content).validate).to be false
      end

      it 'calls log_with_chain for an unknown mapping source' do
        content = base_content(
          'mappings' => [{
            'target_resource' => '/catalogs/other.org/other/1/catalog.yaml',
            'entries' => [{ 'sources' => ['MISSING'], 'targets' => [], 'gap_level' => 'Full Gap' }]
          }]
        )
        expect(Workflow.logger).to receive(:log_with_chain).with(/Unknown control reference 'MISSING'/, anything)
        validator_for(content).validate
      end

      it 'returns true when a mapping entry has no sources' do
        content = base_content(
          'mappings' => [{
            'target_resource' => '/catalogs/other.org/other/1/catalog.yaml',
            'entries' => [{ 'sources' => [], 'targets' => [], 'gap_level' => 'Full Gap' }]
          }]
        )
        expect(validator_for(content).validate).to be true
      end

      it 'returns true when there are no mappings' do
        content = base_content
        expect(validator_for(content).validate).to be true
      end
    end
  end
end
