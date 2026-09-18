require_relative './lib/workflow'
require_relative './lib/catalog_list'

# Uncomment this to use color terminal logger
# Workflow.logger = Workflow::TerminalLogger.new

catalog_list = CatalogList.new

begin
  catalog_list.load_from("frameworks", "catalog") && catalog_list.validate
ensure
  Workflow::Summary.write(catalog_list.catalog_validations, catalog_list.mappings_validated?, catalog_list.origins_validated?)
end

if catalog_list.validated?
  Workflow.logger.notice "All #{catalog_list.size} catalog(s) validated successfully."
else
  exit(1)
end
