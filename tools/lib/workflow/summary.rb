module Workflow
  module Summary
    def self.write(catalog_results, mappings_valid, origins_valid)
      path = ENV['GITHUB_STEP_SUMMARY']
      return unless path

      passed = catalog_results.count { |_, ok| ok }
      failed = catalog_results.size - passed

      File.open(path, 'a') do |f|
        f.puts "## Catalog Validation"
        f.puts

        if catalog_results.empty?
          f.puts "_No catalogs found._"
        else
          f.puts "| Catalog | Status |"
          f.puts "|---------|--------|"
          catalog_results.each do |catalog_path, ok|
            f.puts "| `#{catalog_path}` | #{ok ? '✅' : '❌'} |"
          end
        end

        f.puts "| Cross-catalog mappings | #{mappings_valid ? '✅' : '❌'} |"
        f.puts "| Cross-catalog origins  | #{origins_valid  ? '✅' : '❌'} |"
        f.puts

        if failed == 0 && mappings_valid && origins_valid
          f.puts "> ✅ All #{catalog_results.size} catalog(s) validated successfully."
        else
          issues = []
          issues << "#{failed} catalog(s) failed" if failed > 0
          issues << "cross-catalog mapping validation failed" unless mappings_valid
          issues << "cross-catalog origin validation failed" unless origins_valid
          f.puts "> ❌ #{issues.join('; ')}. See annotations for details."
        end
      end
    end
  end
end
