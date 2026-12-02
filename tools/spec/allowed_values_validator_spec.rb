require 'spec_helper'

RSpec.describe AllowedValuesValidator do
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

  def validator_for(content_hash, component_ids: nil)
    path = write_yaml('catalog.yaml', content_hash)
    data, locations = YamlInclude.load_file_with_locations(path)
    AllowedValuesValidator.new(data, locations, component_ids: component_ids)
  end

  def base_content(**extra)
    {
      'name'       => 'Test',
      'acronym'    => 'T',
      'version'    => '1.0',
      'url'        => 'https://example.com',
      'components' => []
    }.merge(extra)
  end

  def prop_def(key:, value_type:, allowed_values: nil)
    defn = { 'key' => key, 'value_type' => value_type }
    defn['allowed_values'] = allowed_values if allowed_values
    defn
  end

  def component_with_props(id, props = {})
    { 'id' => id, 'class' => 'control', 'title' => id, 'props' => props }
  end

  # ── no prop_definitions ──────────────────────────────────────────────────────

  describe '#validate' do
    it 'returns true when there are no prop_definitions' do
      expect(validator_for(base_content).validate).to be true
    end

    it 'returns true when prop_definitions is empty' do
      content = base_content('prop_definitions' => [])
      expect(validator_for(content).validate).to be true
    end

    # ── prop value validation ────────────────────────────────────────────────

    context 'prop values' do
      it 'returns true when all component props match their definitions' do
        content = base_content(
          'prop_definitions' => [prop_def(key: 'sensitive', value_type: 'boolean')],
          'components'       => [component_with_props('A-01', 'sensitive' => true)]
        )
        expect(validator_for(content).validate).to be true
      end

      it 'returns false for an unknown prop key' do
        content = base_content(
          'prop_definitions' => [prop_def(key: 'known', value_type: 'boolean')],
          'components'       => [component_with_props('A-01', 'unknown_key' => true)]
        )
        expect(validator_for(content).validate).to be false
      end

      it 'logs an error for an unknown prop key' do
        content = base_content(
          'prop_definitions' => [prop_def(key: 'known', value_type: 'boolean')],
          'components'       => [component_with_props('A-01', 'unknown_key' => true)]
        )
        expect(Workflow.logger).to receive(:error).with(/Unknown prop key 'unknown_key'/, anything)
        validator_for(content).validate
      end

      it 'returns false when a boolean prop has a non-boolean value' do
        content = base_content(
          'prop_definitions' => [prop_def(key: 'sensitive', value_type: 'boolean')],
          'components'       => [component_with_props('A-01', 'sensitive' => 'yes')]
        )
        expect(validator_for(content).validate).to be false
      end

      it 'logs an error for an invalid boolean prop value' do
        content = base_content(
          'prop_definitions' => [prop_def(key: 'sensitive', value_type: 'boolean')],
          'components'       => [component_with_props('A-01', 'sensitive' => 'yes')]
        )
        expect(Workflow.logger).to receive(:error).with(/must be boolean/, anything)
        validator_for(content).validate
      end

      it 'returns false when a string prop has a value not in allowed_values' do
        content = base_content(
          'prop_definitions' => [
            prop_def(key: 'tier', value_type: 'string', allowed_values: ['gold', 'silver'])
          ],
          'components' => [component_with_props('A-01', 'tier' => 'bronze')]
        )
        expect(validator_for(content).validate).to be false
      end

      it 'logs an error for a string prop with a disallowed value' do
        content = base_content(
          'prop_definitions' => [
            prop_def(key: 'tier', value_type: 'string', allowed_values: ['gold', 'silver'])
          ],
          'components' => [component_with_props('A-01', 'tier' => 'bronze')]
        )
        expect(Workflow.logger).to receive(:error).with(/Invalid value 'bronze' for prop 'tier'/, anything)
        validator_for(content).validate
      end

      it 'returns true when a string prop value is in allowed_values' do
        content = base_content(
          'prop_definitions' => [
            prop_def(key: 'tier', value_type: 'string', allowed_values: ['gold', 'silver'])
          ],
          'components' => [component_with_props('A-01', 'tier' => 'silver')]
        )
        expect(validator_for(content).validate).to be true
      end

      it 'validates props on nested components' do
        nested = {
          'id'         => 'PARENT',
          'class'      => 'domain',
          'title'      => 'Parent',
          'components' => [component_with_props('CHILD', 'tier' => 'invalid')]
        }
        content = base_content(
          'prop_definitions' => [
            prop_def(key: 'tier', value_type: 'string', allowed_values: ['ok'])
          ],
          'components' => [nested]
        )
        expect(validator_for(content).validate).to be false
      end
    end

    # ── applicability validation ─────────────────────────────────────────────

    context 'applicability values' do
      it 'returns true when there are no applicability entries' do
        expect(validator_for(base_content).validate).to be true
      end

      it 'returns true for valid boolean applicability values' do
        content = base_content(
          'applicability' => [{
            'dimension'  => 'in_scope',
            'value_type' => 'boolean',
            'categories' => [{
              'category' => 'all',
              'values'   => [{ 'control_id' => 'A-01', 'value' => true }]
            }]
          }]
        )
        expect(validator_for(content).validate).to be true
      end

      it 'returns false for an invalid boolean applicability value' do
        content = base_content(
          'applicability' => [{
            'dimension'  => 'in_scope',
            'value_type' => 'boolean',
            'categories' => [{
              'category' => 'all',
              'values'   => [{ 'control_id' => 'A-01', 'value' => 'yes' }]
            }]
          }]
        )
        expect(validator_for(content).validate).to be false
      end

      it 'logs an error for an invalid boolean applicability value' do
        content = base_content(
          'applicability' => [{
            'dimension'  => 'in_scope',
            'value_type' => 'boolean',
            'categories' => [{
              'category' => 'all',
              'values'   => [{ 'control_id' => 'A-01', 'value' => 'yes' }]
            }]
          }]
        )
        expect(Workflow.logger).to receive(:error).with(/must be boolean/, anything)
        validator_for(content).validate
      end

      it 'returns true for a valid string applicability value from allowed list' do
        content = base_content(
          'applicability' => [{
            'dimension'     => 'maturity',
            'value_type'    => 'string',
            'allowed_values'=> ['low', 'medium', 'high'],
            'categories'    => [{
              'category' => 'all',
              'values'   => [{ 'control_id' => 'A-01', 'value' => 'medium' }]
            }]
          }]
        )
        expect(validator_for(content).validate).to be true
      end

      it 'returns false for a string applicability value not in the allowed list' do
        content = base_content(
          'applicability' => [{
            'dimension'      => 'maturity',
            'value_type'     => 'string',
            'allowed_values' => ['low', 'medium', 'high'],
            'categories'     => [{
              'category' => 'all',
              'values'   => [{ 'control_id' => 'A-01', 'value' => 'extreme' }]
            }]
          }]
        )
        expect(validator_for(content).validate).to be false
      end

      it 'logs an error for a disallowed applicability string value' do
        content = base_content(
          'applicability' => [{
            'dimension'      => 'maturity',
            'value_type'     => 'string',
            'allowed_values' => ['low', 'medium', 'high'],
            'categories'     => [{
              'category' => 'all',
              'values'   => [{ 'control_id' => 'A-01', 'value' => 'extreme' }]
            }]
          }]
        )
        expect(Workflow.logger).to receive(:error).with(/invalid value 'extreme'/, anything)
        validator_for(content).validate
      end
    end

    # ── applicability control references ─────────────────────────────────────

    context 'applicability control references' do
      def applicability_with_control(control_ref, dimension: 'ownership')
        [{
          'dimension'  => dimension,
          'value_type' => 'boolean',
          'categories' => [{
            'title'  => 'All',
            'values' => [{ 'control_id' => control_ref, 'value' => true }]
          }]
        }]
      end

      it 'skips the check when no component_ids are provided' do
        content = base_content('applicability' => applicability_with_control('GHOST'))
        expect(validator_for(content).validate).to be true
      end

      it 'returns true when all control refs exist in the catalog' do
        content = base_content('applicability' => applicability_with_control('A-01'))
        expect(validator_for(content, component_ids: Set['A-01']).validate).to be true
      end

      it 'returns false when a control ref does not exist' do
        content = base_content('applicability' => applicability_with_control('GHOST'))
        expect(validator_for(content, component_ids: Set['A-01']).validate).to be false
      end

      it 'logs an error naming the unknown control ref and dimension' do
        content = base_content('applicability' => applicability_with_control('GHOST', dimension: 'ownership'))
        expect(Workflow.logger).to receive(:error).with(/Unknown control reference 'GHOST'.*ownership/, anything)
        validator_for(content, component_ids: Set['A-01']).validate
      end

      it 'returns true when there are no applicability entries' do
        expect(validator_for(base_content, component_ids: Set['A-01']).validate).to be true
      end
    end
  end
end
