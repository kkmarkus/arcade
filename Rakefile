# frozen_string_literal: true

require 'rake/testtask'

Rake::TestTask.new(:test) do |t|
  t.libs << 'test' << 'lib'
  t.test_files = FileList['test/**/*_test.rb']
  t.warning = false
end

desc 'Roda o rubocop'
task :rubocop do
  sh 'rubocop'
end

task default: %i[test rubocop]
