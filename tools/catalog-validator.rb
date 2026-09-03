require 'json'
require_relative './lib/workflow'
require_relative './lib/catalog'
require_relative './lib/catalog_list'

include Workflow

catalog_list = CatalogList.new

Dir.glob("catalogs/*/*/*/catalog.*") do |yaml_catalog|
  catalog = Catalog.from_path(yaml_catalog)
  Log.notice "Exploring #{yaml_catalog}"

  if catalog.load
    Log.notice "Loaded #{yaml_catalog}"
  else
    Log.fatal "Failed to load #{yaml_catalog}"
  end

  if catalog.validate
    Log.notice "Validated #{yaml_catalog}"
  else
    Log.fatal "Failed to validate #{yaml_catalog}"
  end

  catalog_list.add catalog
end

if catalog_list.validate_mappings
  Log.notice "Validated mappings accross catalogs"
else
  Log.fatal "Could not validate mappings accross catalogs"
end

Log.notice "Done"
