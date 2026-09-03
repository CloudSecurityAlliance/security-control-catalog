require 'spec_helper'

RSpec.describe CatalogList do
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

  # Build a loaded Catalog whose organization/name/version match the segments
  # in resource_path so that CatalogList#find_catalog can resolve it.
  # e.g. resource_path '/catalogs/a.org/fw-a/1/catalog.yaml' →
  #      org='a.org', name='fw-a', version='1'
  def make_catalog(resource_path, components: [], mappings: nil)
    segments = resource_path.delete_prefix('/catalogs/').split('/')
    org, name, version = segments[0], segments[1], segments[2]

    content = {
      'name'       => name,
      'acronym'    => name.upcase,
      'version'    => version,
      'url'        => 'https://example.com',
      'components' => components
    }
    content['mappings'] = mappings if mappings

    path    = write_yaml("#{org}-#{name}-#{version}.yaml", content)
    catalog = Catalog.new(path, organizaton: org, name: name, version: version)
    catalog.load
    catalog
  end

  def control(id)
    { 'id' => id, 'class' => 'control', 'title' => id }
  end

  def entry(sources:, targets:, gap_level: 'No Gap')
    { 'sources' => sources, 'targets' => targets, 'gap_level' => gap_level }
  end

  let(:list) { CatalogList.new }

  # ── single-target mappings ───────────────────────────────────────────────────

  describe '#validate_mappings (single target)' do
    let(:target_path)  { '/catalogs/target.org/target/1/catalog.yaml' }
    let(:source_path)  { '/catalogs/source.org/source/1/catalog.yaml' }

    it 'returns true when all target references exist in the target catalog' do
      target = make_catalog(target_path, components: [control('T-01')])
      source = make_catalog(source_path, components: [control('S-01')], mappings: [{
        'target_resource' => target_path,
        'entries'         => [entry(sources: ['S-01'], targets: ['T-01'])]
      }])
      list.add(target)
      list.add(source)
      expect(list.validate_mappings).to be true
    end

    it 'returns true when targets is empty (Full Gap entry)' do
      target = make_catalog(target_path, components: [])
      source = make_catalog(source_path, components: [control('S-01')], mappings: [{
        'target_resource' => target_path,
        'entries'         => [entry(sources: ['S-01'], targets: [], gap_level: 'Full Gap')]
      }])
      list.add(target)
      list.add(source)
      expect(list.validate_mappings).to be true
    end

    it 'returns false when a target reference does not exist in the target catalog' do
      target = make_catalog(target_path, components: [control('T-01')])
      source = make_catalog(source_path, components: [], mappings: [{
        'target_resource' => target_path,
        'entries'         => [entry(sources: [], targets: ['T-MISSING'])]
      }])
      list.add(target)
      list.add(source)
      expect(list.validate_mappings).to be false
    end

    it 'reports the unknown target reference' do
      target = make_catalog(target_path, components: [])
      source = make_catalog(source_path, components: [], mappings: [{
        'target_resource' => target_path,
        'entries'         => [entry(sources: [], targets: ['T-MISSING'])]
      }])
      list.add(target)
      list.add(source)
      expect(Log).to receive(:log_with_chain).with(/T-MISSING/, anything)
      list.validate_mappings
    end

    it 'reports the file and line of the offending target' do
      target = make_catalog(target_path, components: [])
      source = make_catalog(source_path, components: [], mappings: [{
        'target_resource' => target_path,
        'entries'         => [entry(sources: [], targets: ['T-MISSING'])]
      }])
      list.add(target)
      list.add(source)
      expect(Log).to receive(:log_with_chain) do |_msg, loc|
        expect(loc).not_to be_nil
        expect(loc[:line]).to be_a(Integer)
      end
      list.validate_mappings
    end

    it 'returns false and reports an error when the target catalog is not found' do
      source = make_catalog(source_path, components: [], mappings: [{
        'target_resource' => '/catalogs/missing.org/missing/1/catalog.yaml',
        'entries'         => [entry(sources: [], targets: [])]
      }])
      list.add(source)
      expect(Log).to receive(:error).with(/not found/, anything)
      expect(list.validate_mappings).to be false
    end
  end

  # ── multi-target mappings ────────────────────────────────────────────────────

  describe '#validate_mappings (multi-target)' do
    let(:path_a)      { '/catalogs/a.org/fw-a/1/catalog.yaml' }
    let(:path_b)      { '/catalogs/b.org/fw-b/1/catalog.yaml' }
    let(:source_path) { '/catalogs/source.org/source/1/catalog.yaml' }

    it 'returns true when all alias-prefixed references exist' do
      target_a = make_catalog(path_a, components: [control('A-01')])
      target_b = make_catalog(path_b, components: [control('B-01')])
      source   = make_catalog(source_path, components: [control('S-01')], mappings: [{
        'target_resources' => { 'fa' => path_a, 'fb' => path_b },
        'entries'          => [entry(sources: ['S-01'], targets: ['fa:A-01', 'fb:B-01'])]
      }])
      list.add(target_a)
      list.add(target_b)
      list.add(source)
      expect(list.validate_mappings).to be true
    end

    it 'returns false when a target is missing the alias prefix' do
      target_a = make_catalog(path_a, components: [control('A-01')])
      source   = make_catalog(source_path, components: [], mappings: [{
        'target_resources' => { 'fa' => path_a },
        'entries'          => [entry(sources: [], targets: ['A-01'])]  # no fa: prefix
      }])
      list.add(target_a)
      list.add(source)
      expect(list.validate_mappings).to be false
    end

    it 'reports an error for a target missing the alias prefix' do
      target_a = make_catalog(path_a, components: [])
      source   = make_catalog(source_path, components: [], mappings: [{
        'target_resources' => { 'fa' => path_a },
        'entries'          => [entry(sources: [], targets: ['A-01'])]
      }])
      list.add(target_a)
      list.add(source)
      expect(Log).to receive(:log_with_chain).with(/missing alias prefix/, anything)
      list.validate_mappings
    end

    it 'returns false when a target uses an unknown alias' do
      target_a = make_catalog(path_a, components: [])
      source   = make_catalog(source_path, components: [], mappings: [{
        'target_resources' => { 'fa' => path_a },
        'entries'          => [entry(sources: [], targets: ['unknown:A-01'])]
      }])
      list.add(target_a)
      list.add(source)
      expect(list.validate_mappings).to be false
    end

    it 'reports an error for an unknown alias' do
      target_a = make_catalog(path_a, components: [])
      source   = make_catalog(source_path, components: [], mappings: [{
        'target_resources' => { 'fa' => path_a },
        'entries'          => [entry(sources: [], targets: ['unknown:A-01'])]
      }])
      list.add(target_a)
      list.add(source)
      expect(Log).to receive(:log_with_chain).with(/Unknown alias 'unknown'/, anything)
      list.validate_mappings
    end

    it 'returns false when the component id after the alias does not exist' do
      target_a = make_catalog(path_a, components: [control('A-01')])
      source   = make_catalog(source_path, components: [], mappings: [{
        'target_resources' => { 'fa' => path_a },
        'entries'          => [entry(sources: [], targets: ['fa:MISSING'])]
      }])
      list.add(target_a)
      list.add(source)
      expect(list.validate_mappings).to be false
    end

    it 'reports an error naming the missing component' do
      target_a = make_catalog(path_a, components: [])
      source   = make_catalog(source_path, components: [], mappings: [{
        'target_resources' => { 'fa' => path_a },
        'entries'          => [entry(sources: [], targets: ['fa:MISSING'])]
      }])
      list.add(target_a)
      list.add(source)
      expect(Log).to receive(:log_with_chain).with(/Unknown component 'MISSING'/, anything)
      list.validate_mappings
    end

    it 'returns false when a target catalog for an alias is not found' do
      source = make_catalog(source_path, components: [], mappings: [{
        'target_resources' => { 'fa' => '/catalogs/missing.org/missing/1/catalog.yaml' },
        'entries'          => [entry(sources: [], targets: [])]
      }])
      list.add(source)
      expect(Log).to receive(:error).with(/not found for alias 'fa'/, anything)
      expect(list.validate_mappings).to be false
    end
  end
end
