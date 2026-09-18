require 'spec_helper'

RSpec.describe Catalog do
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

  def write_raw(filename, content_str)
    path = File.join(@dir, filename)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, content_str)
    path
  end

  def minimal_content(version: '1.0', components: [])
    {
      'name'       => 'Test Framework',
      'acronym'    => 'TF',
      'version'    => version,
      'url'        => 'https://example.com',
      'components' => components
    }
  end

  def loaded_catalog(components: [], version: '1.0', org: 'test.org', name: 'test', extra: {})
    content = minimal_content(version: version, components: components).merge(extra)
    path    = write_yaml('catalog.yaml', content)
    catalog = Catalog.new(path, organization: org, name: name, version: version)
    catalog.load
    catalog
  end

  # ── from_path ────────────────────────────────────────────────────────────────

  describe '.from_path' do
    it 'extracts organization, name, and version from the path segments' do
      catalog = Catalog.from_path('catalogs/my.org/my-framework/2.1/catalog.yaml')
      expect(catalog.organization).to eq('my.org')
      expect(catalog.name).to eq('my-framework')
      expect(catalog.version).to eq('2.1')
    end

    it 'raises ArgumentError for a path too short to contain org/name/version' do
      expect { Catalog.from_path('catalog.yaml') }.to raise_error(ArgumentError)
    end
  end

  # ── load ─────────────────────────────────────────────────────────────────────

  describe '#load' do
    it 'populates content from the YAML file' do
      catalog = loaded_catalog
      expect(catalog.content['name']).to eq('Test Framework')
    end

    it 'populates the locations tree' do
      catalog = loaded_catalog
      expect(catalog.locations).to include(:children)
    end

    it 'returns true on success' do
      path    = write_yaml('catalog.yaml', minimal_content)
      catalog = Catalog.new(path, organization: 'org', name: 'name', version: '1.0')
      expect(catalog.load).to be true
    end

    context 'when the YAML has a syntax error' do
      it 'returns a falsy value' do
        path    = write_raw('catalog.yaml', "key: :\n  bad\n")
        catalog = Catalog.new(path, organization: 'org', name: 'name', version: '1.0')
        expect(catalog.load).to be_falsy
      end

      it 'logs an error with the file and a line number of the syntax problem' do
        path    = write_raw('catalog.yaml', "key: :\n  bad\n")
        catalog = Catalog.new(path, organization: 'org', name: 'name', version: '1.0')
        expect(Workflow.logger).to receive(:error).with(anything, hash_including(file: anything, line: be_an(Integer)))
        catalog.load
      end
    end

    context 'when an $include target is missing' do
      it 'returns a falsy value' do
        path    = write_raw('catalog.yaml', "content:\n  $include: missing.yaml\n")
        catalog = Catalog.new(path, organization: 'org', name: 'name', version: '1.0')
        expect(catalog.load).to be_falsy
      end

      it 'logs an error describing the missing file' do
        path    = write_raw('catalog.yaml', "content:\n  $include: missing.yaml\n")
        catalog = Catalog.new(path, organization: 'org', name: 'name', version: '1.0')
        expect(Workflow.logger).to receive(:error).with(/not found/i, anything)
        catalog.load
      end

      it 'logs "included from" with the correct line when the chain has multiple levels' do
        write_raw('middle.yaml', "nested:\n  $include: missing.yaml\n")
        path    = write_raw('catalog.yaml', "content:\n  $include: middle.yaml\n")
        catalog = Catalog.new(path, organization: 'org', name: 'name', version: '1.0')
        expect(Workflow.logger).to receive(:error).with(/not found/i, hash_including(line: 2))
        expect(Workflow.logger).to receive(:error).with(/included from/i, hash_including(line: 2))
        catalog.load
      end
    end
  end

  # ── component_ids ────────────────────────────────────────────────────────────

  describe '#component_ids' do
    it 'collects top-level component ids' do
      components = [
        { 'id' => 'FOO-01', 'class' => 'control', 'title' => 'First' },
        { 'id' => 'FOO-02', 'class' => 'control', 'title' => 'Second' }
      ]
      catalog = loaded_catalog(components: components)
      expect(catalog.component_ids).to include('FOO-01', 'FOO-02')
    end

    it 'collects nested component ids recursively' do
      components = [{
        'id'    => 'DOMAIN',
        'class' => 'domain',
        'title' => 'A domain',
        'components' => [
          { 'id' => 'DOMAIN-01', 'class' => 'control', 'title' => 'A control' },
          { 'id' => 'DOMAIN-02', 'class' => 'control', 'title' => 'Another control' }
        ]
      }]
      catalog = loaded_catalog(components: components)
      expect(catalog.component_ids).to include('DOMAIN', 'DOMAIN-01', 'DOMAIN-02')
    end
  end

  # ── includes_component_id? ───────────────────────────────────────────────────

  describe '#includes_component_id?' do
    let(:catalog) do
      loaded_catalog(components: [{ 'id' => 'A-01', 'class' => 'control', 'title' => 'Test' }])
    end

    it 'returns true for an id that exists' do
      expect(catalog.includes_component_id?('A-01')).to be true
    end

    it 'returns false for an id that does not exist' do
      expect(catalog.includes_component_id?('MISSING')).to be false
    end
  end

  # ── validate_unique_ids ──────────────────────────────────────────────────────

  describe '#validate_unique_ids' do
    it 'returns true when all component ids are unique' do
      components = [
        { 'id' => 'A-01', 'class' => 'control', 'title' => 'First' },
        { 'id' => 'A-02', 'class' => 'control', 'title' => 'Second' }
      ]
      expect(loaded_catalog(components: components).validate_unique_ids).to be true
    end

    it 'returns false when a duplicate id is present' do
      components = [
        { 'id' => 'A-01', 'class' => 'control', 'title' => 'First' },
        { 'id' => 'A-01', 'class' => 'control', 'title' => 'Duplicate' }
      ]
      expect(loaded_catalog(components: components).validate_unique_ids).to be false
    end

    it 'reports an error naming the duplicate id' do
      components = [
        { 'id' => 'A-01', 'class' => 'control', 'title' => 'First' },
        { 'id' => 'A-01', 'class' => 'control', 'title' => 'Duplicate' }
      ]
      expect(Workflow.logger).to receive(:log_with_chain).with(/Duplicate component id 'A-01'/, anything)
      loaded_catalog(components: components).validate_unique_ids
    end

    it 'reports the location of the first occurrence' do
      components = [
        { 'id' => 'A-01', 'class' => 'control', 'title' => 'First' },
        { 'id' => 'A-01', 'class' => 'control', 'title' => 'Duplicate' }
      ]
      expect(Workflow.logger).to receive(:error).with(/first seen/, anything)
      loaded_catalog(components: components).validate_unique_ids
    end

    it 'detects duplicates in deeply nested components' do
      components = [{
        'id'    => 'DOMAIN',
        'class' => 'domain',
        'title' => 'Domain',
        'components' => [
          { 'id' => 'D-01', 'class' => 'control', 'title' => 'First' },
          { 'id' => 'D-01', 'class' => 'control', 'title' => 'Duplicate' }
        ]
      }]
      expect(loaded_catalog(components: components).validate_unique_ids).to be false
    end

    it 'detects a duplicate between a parent and a child id' do
      components = [{
        'id'    => 'SHARED',
        'class' => 'domain',
        'title' => 'Domain',
        'components' => [
          { 'id' => 'SHARED', 'class' => 'control', 'title' => 'Same id as parent' }
        ]
      }]
      expect(loaded_catalog(components: components).validate_unique_ids).to be false
    end
  end

  # ── validate_version ─────────────────────────────────────────────────────────

  describe '#validate_version' do
    it 'returns true when the content version exactly matches the path version' do
      expect(loaded_catalog(version: '2.0').validate_version).to be true
    end

    it 'returns true when the content version starts with the path version (revision suffix)' do
      content = minimal_content(version: '1.1.2')
      path    = write_yaml('catalog.yaml', content)
      catalog = Catalog.new(path, organization: 'org', name: 'name', version: '1.1')
      catalog.load
      expect(catalog.validate_version).to be true
    end

    it 'returns false and logs an error when the versions do not match' do
      content = minimal_content(version: '9.9')
      path    = write_yaml('catalog.yaml', content)
      catalog = Catalog.new(path, organization: 'org', name: 'name', version: '1.0')
      catalog.load
      expect(Workflow.logger).to receive(:error).with(/version/, anything)
      expect(catalog.validate_version).to be false
    end
  end

  # ── validate_schema ──────────────────────────────────────────────────────────
  # NOTE: validate_schema reads schema/catalog.schema.json relative to the
  # working directory. Run specs from the project root:
  #   bundle exec rspec tools/spec/

  describe '#validate_schema' do
    it 'returns true for a minimal valid catalog' do
      expect(loaded_catalog.validate_schema).to be true
    end

    it 'returns false and reports errors when required fields are missing' do
      path    = write_yaml('catalog.yaml', { 'name' => 'Incomplete' })
      catalog = Catalog.new(path, organization: 'org', name: 'name', version: '1')
      catalog.load
      expect(Workflow.logger).to receive(:error).at_least(:once)
      expect(catalog.validate_schema).to be false
    end
  end
end
