# frozen_string_literal: true

require "parallel"

require_relative "../lib/ephem/tasks/validate_accuracy"
require_relative "../lib/ephem/tasks/validate_all"
require_relative "../lib/ephem/tasks/validate_testpo"

desc "
Validate accuracy of library by comparing with python-jplephem.
Usage: rake validate_accuracy date=1900 kernel=de440 target=1
"
task :validate_accuracy do
  date = ENV["date"]
  kernel = ENV["kernel"]
  target = ENV["target"]

  unless date && kernel && target
    puts "Error: All parameters are required"
    puts "Usage: rake validate_accuracy date=2000 kernel=de440s target=1"
    exit 1
  end

  comparison = Ephem::Tasks::ValidateAccuracy
    .run(date: date, kernel: kernel, target: target)
  exit 1 unless comparison.passed?
end

namespace :validate_accuracy do
  desc "
  Validate accuracy of library against the IMCCE testpo files.
  Usage: rake validate_accuracy:testpo [kernel=inpop21a]
  "
  task :testpo do
    kernels = ENV["kernel"] ? [ENV["kernel"]] : Ephem::Tasks::ValidateTestpo::KERNELS.keys
    comparisons = kernels.map do |kernel|
      Ephem::Tasks::ValidateTestpo.run(kernel: kernel)
    end
    exit 1 unless comparisons.all?(&:passed?)
  end

  desc "
  Run every validation and write tmp/accuracy/report.json.
  Usage: rake validate_accuracy:all
  "
  task :all do
    parallel = lambda do |items, &block|
      Parallel.map(items, in_processes: 10, &block)
    end
    report = Ephem::Tasks::ValidateAll.new(map: parallel).run
    exit 1 unless report.passed?
  end
end
