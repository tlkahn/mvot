# frozen_string_literal: true

require_relative "lib/rbai/version"

Gem::Specification.new do |spec|
  spec.name = "rbai"
  spec.version = Rbai::VERSION
  spec.authors = ["tlkahn"]
  spec.email = ["joshgy@gmail.com"]

  spec.summary = "LLM ruby client"
  spec.description = "LLM ruby client"
  spec.homepage = "https://github.com/tlkahn/rbai"
  spec.required_ruby_version = ">= 3.2.0"

  # spec.metadata["allowed_push_host"] = "TODO: Set to your gem server 'https://example.com'"
  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "https://github.com/tlkahn/rbai"

  # Vendored inside the mvot repo, so list files with a glob rather than `git ls-files`.
  spec.files = Dir.glob(["lib/**/*.rb", "sig/**/*.rbs", "README.md"], base: __dir__)
  spec.bindir = "exe"
  spec.executables = spec.files.grep(%r{\Aexe/}) { |f| File.basename(f) }
  spec.require_paths = ["lib"]

  # Uncomment to register a new dependency of your gem
  spec.add_dependency "httparty", "~> 0.23.1"

  # For more information and examples about making a new gem, check out our
  # guide at: https://bundler.io/guides/creating_gem.html
end
