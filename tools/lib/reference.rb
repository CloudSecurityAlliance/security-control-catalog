class Reference
  FULL_PREFIX = '/catalogs/'.freeze

  attr_reader :raw

  def self.parse(str)
    new(str.to_s.strip)
  end

  def initialize(raw)
    @raw = raw
  end

  def short?
    !@raw.start_with?(FULL_PREFIX)
  end

  def full?
    @raw.start_with?(FULL_PREFIX)
  end

  # The leaf component id — the part that matches a component's `id` field.
  def id
    component_ids.last
  end

  # For full refs: ["A&A", "A&A-01"]. For short refs: [raw].
  def component_ids
    @component_ids ||= full? ? segments.drop(3) : [@raw]
  end

  # Full-ref metadata — nil for short refs.
  def organization
    segments[0] if full?
  end

  def catalog_name
    segments[1] if full?
  end

  def version
    segments[2] if full?
  end

  # True when this is a full ref pointing at the given catalog's org/name/version.
  # Always false for short refs (they implicitly belong to whichever catalog
  # they appear in, so the question of "same catalog?" doesn't arise).
  def same_catalog?(catalog)
    full? &&
      organization == catalog.organization &&
      catalog_name == catalog.name &&
      version      == catalog.version
  end

  # Returns true if this reference points to a component that exists in
  # `catalog`. For short refs, searches the whole component tree. For full
  # refs, also verifies org/name/version match before searching.
  def resolve?(catalog)
    return false if full? && !same_catalog?(catalog)
    catalog.component_ids.include?(id)
  end

  def ==(other)
    other.is_a?(Reference) && raw == other.raw
  end

  alias eql? ==

  def hash
    raw.hash
  end

  def to_s
    raw
  end

  def inspect
    short? ? "#<Reference short:#{raw}>" : "#<Reference full:#{raw}>"
  end

  private

  # For a full ref "/catalogs/org/name/version/A&A/A&A-01",
  # strips the "/catalogs/" prefix then splits on "/".
  # Result: ["org", "name", "version", "A&A", "A&A-01"]
  def segments
    @segments ||= @raw.delete_prefix(FULL_PREFIX).split('/')
  end
end
