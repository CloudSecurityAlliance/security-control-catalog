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

  # Build a loaded Catalog whose namespace/organization/name/version match the
  # segments in resource_path so that CatalogList#find_catalog can resolve it.
  # e.g. resource_path '/catalogs/a.org/fw-a/1/catalog.yaml' →
  #      namespace='catalogs', org='a.org', name='fw-a', version='1'
  def make_catalog(resource_path, components: [], mappings: nil)
    parts = resource_path.split('/')
    namespace, org, name, version = parts[1], parts[2], parts[3], parts[4]

    content = {
      'name'       => name,
      'acronym'    => name.upcase,
      'version'    => version,
      'url'        => 'https://example.com',
      'components' => components
    }
    content['mappings'] = mappings if mappings

    path    = write_yaml("#{org}-#{name}-#{version}.yaml", content)
    catalog = Catalog.new(path, namespace: namespace, organization: org, name: name, version: version)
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
      expect(Workflow.logger).to receive(:log_with_chain).with(/T-MISSING/, anything)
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
      expect(Workflow.logger).to receive(:log_with_chain) do |_msg, loc|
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
      expect(Workflow.logger).to receive(:error).with(/not found/, anything)
      expect(list.validate_mappings).to be false
    end
  end

  # ── gap_level / targets consistency ─────────────────────────────────────────

  describe '#validate_mappings (gap consistency)' do
    let(:target_path)  { '/catalogs/target.org/target/1/catalog.yaml' }
    let(:source_path)  { '/catalogs/source.org/source/1/catalog.yaml' }

    def single_mapping(gap_level:, targets:)
      target = make_catalog(target_path, components: targets.map { |id| control(id) })
      source = make_catalog(source_path, components: [], mappings: [{
        'target_resource' => target_path,
        'entries'         => [{ 'sources' => [], 'targets' => targets, 'gap_level' => gap_level }]
      }])
      list.add(target)
      list.add(source)
    end

    it 'returns false when Full Gap has non-empty targets' do
      single_mapping(gap_level: 'Full Gap', targets: ['T-01'])
      expect(list.validate_mappings).to be false
    end

    it 'reports an error when Full Gap has non-empty targets' do
      single_mapping(gap_level: 'Full Gap', targets: ['T-01'])
      expect(Workflow.logger).to receive(:log_with_chain).with(/'Full Gap' entry must have empty targets/, anything)
      list.validate_mappings
    end

    it 'returns false when No Gap has empty targets' do
      single_mapping(gap_level: 'No Gap', targets: [])
      expect(list.validate_mappings).to be false
    end

    it 'reports an error when No Gap has empty targets' do
      single_mapping(gap_level: 'No Gap', targets: [])
      expect(Workflow.logger).to receive(:log_with_chain).with(/'No Gap' entry must have at least one target/, anything)
      list.validate_mappings
    end

    it 'returns false when Partial Gap has empty targets' do
      single_mapping(gap_level: 'Partial Gap', targets: [])
      expect(list.validate_mappings).to be false
    end

    it 'reports an error when Partial Gap has empty targets' do
      single_mapping(gap_level: 'Partial Gap', targets: [])
      expect(Workflow.logger).to receive(:log_with_chain).with(/'Partial Gap' entry must have at least one target/, anything)
      list.validate_mappings
    end

    it 'skips the check and returns true when gap_level is absent' do
      target = make_catalog(target_path, components: [])
      source = make_catalog(source_path, components: [], mappings: [{
        'target_resource' => target_path,
        'entries'         => [{ 'sources' => [], 'targets' => [] }]
      }])
      list.add(target)
      list.add(source)
      expect(list.validate_mappings).to be true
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
      expect(Workflow.logger).to receive(:log_with_chain).with(/missing alias prefix/, anything)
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
      expect(Workflow.logger).to receive(:log_with_chain).with(/Unknown alias 'unknown'/, anything)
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
      expect(Workflow.logger).to receive(:log_with_chain).with(/Unknown component 'MISSING'/, anything)
      list.validate_mappings
    end

    it 'returns false when a target catalog for an alias is not found' do
      source = make_catalog(source_path, components: [], mappings: [{
        'target_resources' => { 'fa' => '/catalogs/missing.org/missing/1/catalog.yaml' },
        'entries'          => [entry(sources: [], targets: [])]
      }])
      list.add(source)
      expect(Workflow.logger).to receive(:error).with(/not found for alias 'fa'/, anything)
      expect(list.validate_mappings).to be false
    end
  end

  # ── origin validation ────────────────────────────────────────────────────────

  describe '#validate_origins' do
    let(:target_path) { '/catalogs/target.org/target/1/catalog.yaml' }
    let(:source_path) { '/catalogs/source.org/source/1/catalog.yaml' }
    let(:origin_ref)  { '/catalogs/target.org/target/1#T-01' }

    def control_with_origin(id, origins)
      { 'id' => id, 'class' => 'control', 'title' => id, 'origin' => origins }
    end

    it 'returns true when no components have origins' do
      source = make_catalog(source_path, components: [control('S-01')])
      list.add(source)
      expect(list.validate_origins).to be true
    end

    it 'returns true when all origin refs point to existing catalogs and controls' do
      target = make_catalog(target_path, components: [control('T-01')])
      source = make_catalog(source_path, components: [control_with_origin('S-01', [origin_ref])])
      list.add(target)
      list.add(source)
      expect(list.validate_origins).to be true
    end

    it 'returns false when the origin catalog is not found' do
      source = make_catalog(source_path, components: [
        control_with_origin('S-01', ['/catalogs/ghost.org/ghost/1#G-01'])
      ])
      list.add(source)
      expect(list.validate_origins).to be false
    end

    it 'logs an error naming the missing catalog' do
      source = make_catalog(source_path, components: [
        control_with_origin('S-01', ['/catalogs/ghost.org/ghost/1#G-01'])
      ])
      list.add(source)
      expect(Workflow.logger).to receive(:error).with(/Origin catalog not found/, anything)
      list.validate_origins
    end

    it 'returns false when the origin control does not exist in the target catalog' do
      target = make_catalog(target_path, components: [control('T-01')])
      source = make_catalog(source_path, components: [
        control_with_origin('S-01', ['/catalogs/target.org/target/1#GHOST'])
      ])
      list.add(target)
      list.add(source)
      expect(list.validate_origins).to be false
    end

    it 'logs an error naming the missing origin control' do
      target = make_catalog(target_path, components: [control('T-01')])
      source = make_catalog(source_path, components: [
        control_with_origin('S-01', ['/catalogs/target.org/target/1#GHOST'])
      ])
      list.add(target)
      list.add(source)
      expect(Workflow.logger).to receive(:error).with(/Unknown origin control 'GHOST'/, anything)
      list.validate_origins
    end

    it 'validates origins on nested components' do
      target = make_catalog(target_path, components: [control('T-01')])
      nested = {
        'id' => 'DOMAIN', 'class' => 'domain', 'title' => 'Domain',
        'components' => [control_with_origin('S-01', ['/catalogs/target.org/target/1#GHOST'])]
      }
      source = make_catalog(source_path, components: [nested])
      list.add(target)
      list.add(source)
      expect(list.validate_origins).to be false
    end

    it 'resolves origins across a non-catalogs namespace' do
      target = make_catalog('/frameworks/target.org/target/1/catalog.yaml', components: [control('T-01')])
      source = make_catalog('/frameworks/source.org/source/1/catalog.yaml', components: [
        control_with_origin('S-01', ['/frameworks/target.org/target/1#T-01'])
      ])
      list.add(target)
      list.add(source)
      expect(list.validate_origins).to be true
    end
  end
end
