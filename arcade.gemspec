# frozen_string_literal: true

require_relative 'lib/arcade/version'

Gem::Specification.new do |spec|
  spec.name = 'arcade'
  spec.version = Arcade::VERSION
  spec.summary = 'Arcade de terminal com 8 jogos, perfis, gems e ranking'
  spec.authors = ['Arcade']
  spec.license = 'MIT'
  spec.required_ruby_version = '>= 3.3'
  spec.files = Dir['lib/**/*.rb', 'bin/*', 'data/*', 'README.md']
  spec.bindir = 'bin'
  spec.executables = ['arcade']
  spec.require_paths = ['lib']
  spec.add_dependency 'unicode-display_width', '>= 2.5', '< 4'
  spec.metadata['rubygems_mfa_required'] = 'true'
end
