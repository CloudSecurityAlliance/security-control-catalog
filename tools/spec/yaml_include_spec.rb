require 'spec_helper'

RSpec.describe YamlInclude do
  around(:each) do |example|
    Dir.mktmpdir do |dir|
      @dir = dir
      example.run
    end
  end

  def write(relative_path, content)
    path = File.join(@dir, relative_path)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, content)
    path
  end

  # ── load_file ────────────────────────────────────────────────────────────────

  describe '.load_file' do
    it 'returns the parsed data from a simple YAML file' do
      path = write('catalog.yaml', "name: Test\nversion: '1'\n")
      data = YamlInclude.load_file(path)
      expect(data['name']).to eq('Test')
      expect(data['version']).to eq('1')
    end

    it 'raises SyntaxErrorWrapper for malformed YAML' do
      path = write('bad.yaml', "key: :\n  bad\n")
      expect { YamlInclude.load_file(path) }.to raise_error(YamlInclude::SyntaxErrorWrapper)
    end

    it 'raises IncludeError when the file does not exist' do
      expect { YamlInclude.load_file(File.join(@dir, 'nonexistent.yaml')) }
        .to raise_error(YamlInclude::IncludeError, /not found/i)
    end
  end

  # ── load_file_with_locations ─────────────────────────────────────────────────

  describe '.load_file_with_locations' do
    it 'returns [data, locations] with the expected keys' do
      path = write('catalog.yaml', "name: Test\n")
      data, locations = YamlInclude.load_file_with_locations(path)
      expect(data).to be_a(Hash)
      expect(locations).to include(:file, :line, :column, :children)
    end

    it 'records the correct file in each location node' do
      path = write('catalog.yaml', "name: Test\n")
      _, locations = YamlInclude.load_file_with_locations(path)
      expect(locations[:children]['name'][:file].to_s).to eq(path)
    end

    it 'records the correct line numbers for top-level keys' do
      path = write('catalog.yaml', "name: Test\nversion: '1'\n")
      _, locations = YamlInclude.load_file_with_locations(path)
      expect(locations[:children]['name'][:line]).to eq(1)
      expect(locations[:children]['version'][:line]).to eq(2)
    end

    it 'tracks line numbers inside nested mappings' do
      path = write('catalog.yaml', "outer:\n  inner: value\n")
      _, locations = YamlInclude.load_file_with_locations(path)
      inner_loc = locations[:children]['outer'][:children]['inner']
      expect(inner_loc[:line]).to eq(2)
    end

    it 'tracks positions inside sequences' do
      path = write('catalog.yaml', "items:\n  - first\n  - second\n")
      _, locations = YamlInclude.load_file_with_locations(path)
      items_loc = locations[:children]['items']
      expect(items_loc[:children][0][:line]).to eq(2)
      expect(items_loc[:children][1][:line]).to eq(3)
    end

    context '$include' do
      it 'resolves a $include directive and merges the child data' do
        write('child.yaml', "key: value\n")
        path = write('root.yaml', "$include: child.yaml\n")
        data, = YamlInclude.load_file_with_locations(path)
        expect(data['key']).to eq('value')
      end

      it 'resolves a $include nested inside a parent structure' do
        write('child.yaml', "child_key: child_value\n")
        path = write('root.yaml', "parent_key: parent_value\nincluded:\n  $include: child.yaml\n")
        data, = YamlInclude.load_file_with_locations(path)
        expect(data['parent_key']).to eq('parent_value')
        expect(data['included']['child_key']).to eq('child_value')
      end

      it 'includes a .md file as a raw string scalar' do
        write('intro.md', "# Hello\nThis is content.\n")
        path = write('catalog.yaml', "description:\n  $include: intro.md\n")
        data, = YamlInclude.load_file_with_locations(path)
        expect(data['description']).to include('# Hello')
      end

      it 'records the $include source in the chain of the included location nodes' do
        write('child.yaml', "key: value\n")
        path = write('root.yaml', "$include: child.yaml\n")
        _, locations = YamlInclude.load_file_with_locations(path)
        expect(locations[:children]['key'][:chain]).not_to be_empty
      end

      it 'raises IncludeError when the included file is missing' do
        path = write('catalog.yaml', "content:\n  $include: missing.yaml\n")
        expect { YamlInclude.load_file_with_locations(path) }
          .to raise_error(YamlInclude::IncludeError, /not found/i)
      end

      it 'raises IncludeError for a circular include chain' do
        write('b.yaml', "$include: a.yaml\n")
        path = write('a.yaml', "$include: b.yaml\n")
        expect { YamlInclude.load_file_with_locations(path) }
          .to raise_error(YamlInclude::IncludeError, /circular/i)
      end

      it 'raises IncludeError for an unsupported file extension' do
        write('data.csv', "a,b,c\n")
        path = write('catalog.yaml', "data:\n  $include: data.csv\n")
        expect { YamlInclude.load_file_with_locations(path) }
          .to raise_error(YamlInclude::IncludeError, /unsupported/i)
      end

      it 'resolves an absolute $include path relative to CWD, not the including file' do
        write('shared/data.yaml', "shared: true\n")
        write('sub/root.yaml', "included:\n  $include: /shared/data.yaml\n")
        Dir.chdir(@dir) do
          data, = YamlInclude.load_file_with_locations('sub/root.yaml')
          expect(data['included']['shared']).to eq(true)
        end
      end
    end
  end

  # ── locate ───────────────────────────────────────────────────────────────────

  describe '.locate' do
    let(:locations) do
      path = write('catalog.yaml', "name: Test\nouter:\n  inner: value\nlist:\n  - first\n  - second\n")
      _, locs = YamlInclude.load_file_with_locations(path)
      locs
    end

    it 'returns the root for an empty path' do
      expect(YamlInclude.locate(locations, [])).to eq(locations)
    end

    it 'navigates to a top-level key' do
      loc = YamlInclude.locate(locations, ['name'])
      expect(loc[:line]).to eq(1)
    end

    it 'navigates to a nested key' do
      loc = YamlInclude.locate(locations, ['outer', 'inner'])
      expect(loc[:line]).to eq(3)
    end

    it 'navigates to an array element by index' do
      loc = YamlInclude.locate(locations, ['list', 1])
      expect(loc[:line]).to eq(6)
    end

    it 'returns the deepest reachable node when the path goes past the tree edge' do
      loc = YamlInclude.locate(locations, ['outer', 'nonexistent'])
      expect(loc).not_to be_nil
      # outer's location node records the first line of its value content (line 3),
      # not the line of the key name itself (line 2).
      expect(loc[:line]).to eq(3)
    end
  end

  # ── path_from_json_pointer ───────────────────────────────────────────────────

  describe '.path_from_json_pointer' do
    it 'returns [] for an empty string' do
      expect(YamlInclude.path_from_json_pointer('')).to eq([])
    end

    it 'returns [] for the root pointer "/"' do
      expect(YamlInclude.path_from_json_pointer('/')).to eq([])
    end

    it 'converts a single-segment pointer' do
      expect(YamlInclude.path_from_json_pointer('/components')).to eq(['components'])
    end

    it 'converts a multi-segment pointer' do
      expect(YamlInclude.path_from_json_pointer('/components/0/id')).to eq(['components', 0, 'id'])
    end

    it 'casts numeric segments to integers' do
      expect(YamlInclude.path_from_json_pointer('/items/42')).to eq(['items', 42])
    end

    it 'unescapes ~1 to /' do
      expect(YamlInclude.path_from_json_pointer('/a~1b')).to eq(['a/b'])
    end

    it 'unescapes ~0 to ~' do
      expect(YamlInclude.path_from_json_pointer('/a~0b')).to eq(['a~b'])
    end
  end

  # ── describe_location ────────────────────────────────────────────────────────

  describe '.describe_location' do
    it 'returns "unknown location" for nil' do
      expect(YamlInclude.describe_location(nil)).to eq('unknown location')
    end

    it 'formats a basic location as file:line:col' do
      loc = { file: 'foo.yaml', line: 10, column: 3, chain: [] }
      expect(YamlInclude.describe_location(loc)).to eq('foo.yaml:10:3')
    end

    it 'appends each chain frame as an "included from" line' do
      loc = {
        file: 'child.yaml', line: 5, column: 1,
        chain: [{ file: 'root.yaml', line: 2, column: 1 }]
      }
      result = YamlInclude.describe_location(loc)
      expect(result).to include('child.yaml:5:1')
      expect(result).to include('root.yaml:2:1')
    end
  end
end
