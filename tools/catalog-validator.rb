require 'json'
require_relative './lib/workflow'
require_relative './lib/catalog'
require_relative './lib/catalog_list'

include Workflow

catalog_list    = CatalogList.new
catalog_results = {}
mappings_valid  = false

begin
  Dir.glob("catalogs/*/*/*/catalog.*").sort.each do |yaml_catalog|
    catalog = Catalog.from_path(yaml_catalog)

    Log.group(yaml_catalog) do
      if catalog.load
        valid = catalog.validate
        catalog_results[yaml_catalog] = valid
        Log.error "Catalog #{yaml_catalog} failed validation" unless valid
        catalog_list.add(catalog)
      else
        Log.error "Failed to load #{yaml_catalog}"
        catalog_results[yaml_catalog] = false
      end
    end
  end

  Log.group("Cross-catalog mappings") do
    mappings_valid = catalog_list.validate_mappings
    Log.error "Cross-catalog mapping validation failed" unless mappings_valid
  end
ensure
  Workflow::Summary.write(catalog_results, mappings_valid)
end

all_valid = catalog_results.values.all? && mappings_valid
if all_valid
  Log.notice "All #{catalog_results.size} catalog(s) validated successfully."
else
  exit(1)
end
