# frozen_string_literal: true

require_relative "lib/boxlite/version"

Gem::Specification.new do |spec|
  spec.name = "boxlite"
  spec.version = BoxLite::VERSION
  spec.authors = ["Dorian Zheng"]
  spec.email = ["xingzhengde72@gmail.com"]

  spec.summary = "Ruby SDK for BoxLite"
  spec.description = "Create and control BoxLite sandboxes from Ruby over the REST API."
  spec.homepage = "https://github.com/boxlite-ai/boxlite"
  spec.license = "Apache-2.0"
  spec.required_ruby_version = ">= 3.3.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = "#{spec.homepage}/tree/main/sdks/ruby"
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/sdks/ruby/CHANGELOG.md"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir.chdir(__dir__) do
    Dir["lib/**/*.rb", "sig/**/*.rbi", "README.md", "CHANGELOG.md"]
  end
  spec.require_paths = ["lib"]

  spec.add_dependency "websocket-driver", "~> 0.8"
end
