class CatalogList
  def initialize
    @catalogs = []
  end

  def add(catalog)
    @catalogs << catalog
  end

  def validate_mappings
    true
  end
end
