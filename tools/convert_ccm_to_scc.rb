require 'yaml'

ccm = YAML.load_file(ARGV[0])

scc = {
  "name" => ccm["name"],
  "acronym" => ccm["acronym"],
  "version" => ccm["version"],
  "url" => ccm["url"],
}

scc_domains = []
ccm["domains"].each do |domain|
  scc_controls = []
  domain["controls"].each do |control|
    scc_controls << {
      "id" => control["id"],
      "class" => "control",
      "content" => control["specification"],
      "props" => {
        "control_type" => control["control_type"],
      }
    }
  end
  scc_domains << {
    "id" => domain["id"],
    "class" => "domain",
    "components" => scc_controls,
  }
end

scc["components"] = scc_domains

puts scc.to_yaml
