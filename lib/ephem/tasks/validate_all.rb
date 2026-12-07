# frozen_string_literal: true

require_relative "accuracy_report"
require_relative "validate_accuracy"
require_relative "validate_testpo"

module Ephem
  module Tasks
    class ValidateAll
      DATE = "2000"
      TARGETS = (1..10).map(&:to_s).freeze

      SEQUENTIAL = ->(items, &block) { items.map(&block) }

      JPLEPHEM = lambda do |kernel, target|
        ValidateAccuracy.run(date: DATE, kernel: kernel, target: target)
      end

      TESTPO = ->(kernel) { ValidateTestpo.run(kernel: kernel) }

      attr_reader :report

      def initialize(
        report: AccuracyReport.new,
        map: SEQUENTIAL,
        jplephem: JPLEPHEM,
        testpo: TESTPO,
        jplephem_kernels: ValidateAccuracy::KERNELS.keys,
        testpo_kernels: ValidateTestpo::KERNELS.keys
      )
        @report = report
        @map = map
        @jplephem = jplephem
        @testpo = testpo
        @jplephem_kernels = jplephem_kernels
        @testpo_kernels = testpo_kernels
      end

      def run
        written = false
        begin
          add_jplephem_checks
          add_testpo_checks
          report.finish
          puts "Accuracy report written to #{report.write}"
          written = true
        ensure
          write_without_masking unless written
        end
        report
      end

      private

      def add_jplephem_checks
        runs = jplephem_runs

        runs.group_by { |run| run[:kernel] }.each do |kernel, kernel_runs|
          report.add_jplephem(
            kernel,
            kernel_runs.filter_map { |run| run[:comparison] },
            errors: kernel_runs.select { |run| run[:error] }
              .to_h { |run| [run[:target], run[:error]] }
          )
        end
      end

      def jplephem_runs
        @map.call(@jplephem_kernels.product(TARGETS)) do |kernel, target|
          {kernel: kernel, comparison: @jplephem.call(kernel, target)}
        rescue => error
          {kernel: kernel, target: target, error: error}
        end
      rescue => error
        @jplephem_kernels.map { |kernel| {kernel: kernel, error: error} }
      end

      def add_testpo_checks
        @testpo_kernels.each do |kernel|
          report.add_testpo(kernel, @testpo.call(kernel))
        rescue => error
          report.add_testpo_error(kernel, error)
        end
      end

      def write_without_masking
        puts "Accuracy report written to #{report.write}"
      rescue => error
        warn "Could not write the accuracy report: #{error.message}"
      end
    end
  end
end
