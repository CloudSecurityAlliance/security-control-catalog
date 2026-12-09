require 'psych'
require 'pathname'

# YamlInclude
#
# Resolves a `$include:` sentinel key convention in YAML files, e.g.:
#
#   controls:
#     IAM-01:
#       $include: iam/IAM-01.yaml
#
# Preserves file/line/column info by walking the Psych AST rather than
# the already-loaded Hash. Two things are threaded through the walk:
#
#   - frame_stack:    the trail of $include references that got us to
#                      the current file (for error traces).
#   - a location tree: a second tree, shaped exactly like the resolved
#                      data, holding {file, line, column, chain} at
#                      every position instead of the real value. This
#                      is what lets a *schema* validation error (which
#                      only knows a data path like [:controls,
#                      "IAM-01", :title]) be traced back to a source
#                      file/line after the fact.
module YamlInclude
  class Error < StandardError; end

  class IncludeError < Error
    attr_reader :chain, :problem

    def initialize(message, chain:)
      @chain = chain
      @problem = message
      full_message = trace.empty? ? message : "#{message}\n#{trace}"
      super(full_message)
    end

    def trace
      @trace ||= chain.map { |f| "  from #{f[:file]}:#{f[:line]}:#{f[:column]}" }.join("\n")
    end
  end

  class SyntaxErrorWrapper < Error
    attr_reader :file, :line, :column, :problem

    def initialize(psych_error, file:)
      @file = file
      @line = psych_error.line + 1
      @column = psych_error.column + 1
      @problem = psych_error.problem
      super("YAML syntax error in #{@file}:#{@line}:#{@column} - #{@problem}")
    end
  end

  class << self
    # Backward-compatible entry point: just the resolved data.
    def load_file(path)
      data, _locations = load_file_with_locations(path)
      data
    end

    # Returns [data, location_tree]. Use this when you'll want to trace
    # validation errors back to source files/lines later.
    def load_file_with_locations(path)
      # root = Pathname.new(path).expand_path
      root = Pathname.new(path)
      resolve_file(root, [], [root])
    end

    # Walks `location_tree` along `path` (an array of Hash keys and/or
    # Array indices, matching the shape of the data the tree mirrors)
    # and returns the deepest location node reached. Best-effort: if
    # the path runs off the edge of the tree (e.g. you're pointing at
    # a key added by validation logic rather than present in the
    # source), it returns the last node it *could* reach, so you still
    # get a useful (if slightly coarser) location rather than nil.
    def locate(location_tree, path)
      current = location_tree
      path.each do |key|
        children = current && current[:children]
        nxt =
          case children
          when Hash
            children[key] || children[key.to_s] || (key.respond_to?(:to_sym) && children[key.to_sym])
          when Array
            children[key]
          end
        break unless nxt

        current = nxt
      end
      current
    end

    # Formats a location node (as returned by `locate`) the same way
    # IncludeError formats its chain, e.g.:
    #   controls/iam/IAM-01.yaml:3:10
    #     from controls/iam.yaml:4:15
    def describe_location(location_node)
      return 'unknown location' unless location_node

      base = "#{location_node[:file]}:#{location_node[:line]}:#{location_node[:column]}"
      chain = location_node[:chain] || []
      return base if chain.empty?

      trail = chain.map { |f| "  from #{f[:file]}:#{f[:line]}:#{f[:column]}" }.join("\n")
      "#{base}\n#{trail}"
    end

    # Converts a JSON Pointer (RFC 6901) string, as returned by
    # json_schemer's `data_pointer`, into a path array suitable for
    # `locate`. Unescapes `~1` -> `/` and `~0` -> `~`, and casts
    # purely-numeric segments to Integer so array indices line up with
    # the Array-shaped nodes in the location tree.
    def path_from_json_pointer(pointer)
      return [] if pointer.nil? || pointer.empty? || pointer == '/'

      pointer.sub(%r{\A/}, '').split('/').map do |segment|
        unescaped = segment.gsub('~1', '/').gsub('~0', '~')
        unescaped =~ /\A\d+\z/ ? unescaped.to_i : unescaped
      end
    end

    private

    def resolve_file(path, frame_stack, ancestor_paths)
      ast = parse(path, frame_stack)
      resolve(ast, path, frame_stack, ancestor_paths)
    end

    def parse(path, frame_stack)
      Psych.parse_file(path.to_s)
    rescue Psych::SyntaxError => e
      raise SyntaxErrorWrapper.new(e, file: path)
    rescue Errno::ENOENT
      raise IncludeError.new("File not found: #{path}", chain: frame_stack)
    end

    def check_for_cycle!(target, frame_stack, ancestor_paths)
      return unless ancestor_paths.include?(target)

      cycle_trail = (ancestor_paths + [target]).map(&:to_s).join(' -> ')
      raise IncludeError.new("Circular $include detected: #{cycle_trail}", chain: frame_stack)
    end

    # Returns [value, location_node] for any AST node.
    def resolve(node, current_file, frame_stack, ancestor_paths)
      case node
      when Psych::Nodes::Stream
        resolve(node.children.first, current_file, frame_stack, ancestor_paths)
      when Psych::Nodes::Document
        resolve(node.root, current_file, frame_stack, ancestor_paths)
      when Psych::Nodes::Mapping
        resolve_mapping(node, current_file, frame_stack, ancestor_paths)
      when Psych::Nodes::Sequence
        resolve_sequence(node, current_file, frame_stack, ancestor_paths)
      when Psych::Nodes::Scalar
        [node.to_ruby, leaf_location(node, current_file, frame_stack)]
      else
        [node.to_ruby, leaf_location(node, current_file, frame_stack)]
      end
    end

    def resolve_mapping(node, current_file, frame_stack, ancestor_paths)
      pairs = node.children.each_slice(2).to_a
      include_pair = pairs.find { |key_node, _| key_node.value == '$include' }

      return resolve_include(include_pair, node, current_file, frame_stack, ancestor_paths) if include_pair

      data = {}
      loc_children = {}

      pairs.each do |key_node, value_node|
        key, = resolve(key_node, current_file, frame_stack, ancestor_paths)
        value, value_loc = resolve(value_node, current_file, frame_stack, ancestor_paths)
        data[key] = value
        loc_children[key] = value_loc
      end

      [data, container_location(node, current_file, frame_stack, loc_children)]
    end

    def resolve_sequence(node, current_file, frame_stack, ancestor_paths)
      resolved = node.children.map { |child| resolve(child, current_file, frame_stack, ancestor_paths) }
      data = resolved.map(&:first)
      loc_children = resolved.map(&:last)

      [data, container_location(node, current_file, frame_stack, loc_children)]
    end

    YAML_EXTENSIONS = %w[.yaml .yml].freeze
    RAW_TEXT_EXTENSIONS = %w[.txt .md].freeze

    def resolve_include(include_pair, mapping_node, current_file, frame_stack, ancestor_paths)
      key_node, value_node = include_pair

      if mapping_node.children.size > 2
        extra_keys = mapping_node.children.each_slice(2).map { |k, _| k.value }.reject { |k| k == '$include' }
        raise IncludeError.new(
          "$include must be the only key in its mapping, found extra keys: #{extra_keys.join(', ')}",
          chain: frame_stack + [frame_for(current_file, key_node)]
        )
      end

      rel_path = value_node.value
      # A leading / means "relative to the repository root" (the working
      # directory from which the validator is run), not the filesystem root.
      target = if rel_path.start_with?("/")
        Pathname.new(rel_path.delete_prefix("/"))
      else
        current_file.dirname.join(rel_path)
      end
      here = frame_for(current_file, value_node)
      new_frame_stack = frame_stack + [here]
      extension = target.extname.downcase

      unless YAML_EXTENSIONS.include?(extension) || RAW_TEXT_EXTENSIONS.include?(extension)
        allowed = (YAML_EXTENSIONS + RAW_TEXT_EXTENSIONS).join(', ')
        shown = extension.empty? ? '(no extension)' : extension
        raise IncludeError.new(
          "Unsupported included file type: #{shown} (from #{rel_path}) - only #{allowed} files can be included",
          chain: new_frame_stack
        )
      end

      unless target.exist?
        raise IncludeError.new(
          "Included file not found: #{rel_path} (resolved to #{target})",
          chain: new_frame_stack
        )
      end

      if YAML_EXTENSIONS.include?(extension)
        check_for_cycle!(target, new_frame_stack, ancestor_paths)

        # The spliced-in subtree's own location nodes already carry
        # new_frame_stack as their `chain`, so error trails through
        # here automatically include this include line - no extra
        # wrapping needed.
        resolve_file(target, new_frame_stack, ancestor_paths + [target])
      else
        # .txt / .md: included verbatim as a single string scalar, not
        # parsed as YAML. No further $include resolution happens
        # inside it, so it can't participate in a cycle.
        resolve_raw_text(target, new_frame_stack)
      end
    end

    def resolve_raw_text(target, frame_stack)
      content = target.read
      location = { file: target, line: 1, column: 1, chain: frame_stack, children: nil }
      [content, location]
    end

    def frame_for(file, node)
      { file: file, line: node.start_line + 1, column: node.start_column + 1 }
    end

    def leaf_location(node, current_file, frame_stack)
      f = frame_for(current_file, node)
      { file: f[:file], line: f[:line], column: f[:column], chain: frame_stack, children: nil }
    end

    def container_location(node, current_file, frame_stack, children)
      f = frame_for(current_file, node)
      { file: f[:file], line: f[:line], column: f[:column], chain: frame_stack, children: children }
    end
  end
end


